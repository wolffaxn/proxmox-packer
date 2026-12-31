#!/usr/bin/env python3
"""Fetch the latest Debian stable and testing netinst releases and update debian/releases.json."""

from __future__ import annotations

import argparse
import json
import pathlib
import re
import sys
import urllib.request

STABLE_RELEASE_URL = "https://deb.debian.org/debian/dists/stable/Release"
TESTING_RELEASE_URL = "https://deb.debian.org/debian/dists/testing/Release"
STABLE_ISO_BASE_URL = "https://cdimage.debian.org/debian-cd/current/amd64/iso-cd"
TESTING_ISO_BASE_URL = "https://cdimage.debian.org/cdimage/weekly-builds/amd64/iso-cd"
DEFAULT_RELEASES_FILE = pathlib.Path(__file__).resolve().parent.parent / "debian" / "releases.json"
USER_AGENT = "proxmox-packer-release-updater/1.0"

STABLE_ISO_RE = re.compile(
    r"^([0-9a-f]{64})\s+\*?(debian-(\d+\.\d+(?:\.\d+)?)-amd64-netinst\.iso)$"
)
TESTING_ISO_RE = re.compile(
    r"^([0-9a-f]{64})\s+\*?(debian-testing-amd64-netinst\.iso)$"
)


def fetch_text(url: str, timeout: int = 30, max_bytes: int | None = None) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw = resp.read(max_bytes) if max_bytes is not None else resp.read()
        return raw.decode("utf-8", errors="replace")


def version_tuple(ver: str) -> tuple[int, ...]:
    return tuple(int(part) for part in ver.split("."))


def parse_release_headers(text: str) -> dict[str, str]:
    headers: dict[str, str] = {}
    for raw_line in text.splitlines():
        if not raw_line or raw_line[0].isspace():
            continue
        if ":" not in raw_line:
            continue
        key, val = raw_line.split(":", 1)
        key = key.strip()
        if key in ("MD5Sum", "SHA1", "SHA256"):
            break
        headers[key] = val.strip()
    return headers


def parse_stable_sha256sums(text: str) -> tuple[str, str, str]:
    matches: list[tuple[tuple[int, ...], str, str, str]] = []
    for raw_line in text.splitlines():
        m = STABLE_ISO_RE.match(raw_line.strip())
        if not m:
            continue
        sha256_hex, filename, ver = m.group(1), m.group(2), m.group(3)
        matches.append((version_tuple(ver), ver, filename, sha256_hex))
    if not matches:
        raise RuntimeError(f"Could not find debian-*-amd64-netinst.iso in {STABLE_ISO_BASE_URL}/SHA256SUMS")
    matches.sort(key=lambda item: item[0], reverse=True)
    _, ver, filename, sha256_hex = matches[0]
    return ver, filename, sha256_hex


def parse_testing_sha256sums(text: str) -> tuple[str, str]:
    for raw_line in text.splitlines():
        m = TESTING_ISO_RE.match(raw_line.strip())
        if m:
            return m.group(2), m.group(1)
    raise RuntimeError(f"Could not find debian-testing-amd64-netinst.iso in {TESTING_ISO_BASE_URL}/SHA256SUMS")


def resolve_releases(fetcher=fetch_text) -> dict[str, dict[str, str]]:
    stable_headers = parse_release_headers(fetcher(STABLE_RELEASE_URL, max_bytes=4096))
    testing_headers = parse_release_headers(fetcher(TESTING_RELEASE_URL, max_bytes=4096))

    stable_codename = stable_headers.get("Codename")
    testing_codename = testing_headers.get("Codename")
    if not stable_codename:
        raise RuntimeError(f"Missing Codename in {STABLE_RELEASE_URL}")
    if not testing_codename:
        raise RuntimeError(f"Missing Codename in {TESTING_RELEASE_URL}")

    stable_ver, stable_file, stable_sha = parse_stable_sha256sums(
        fetcher(f"{STABLE_ISO_BASE_URL}/SHA256SUMS")
    )
    testing_file, testing_sha = parse_testing_sha256sums(
        fetcher(f"{TESTING_ISO_BASE_URL}/SHA256SUMS")
    )

    stable_series = stable_headers.get("Version") or ".".join(stable_ver.split(".")[:2])

    return {
        "stable": {
            "version": stable_ver,
            "series": stable_series,
            "codename": stable_codename,
            "name": stable_codename.capitalize(),
            "iso_url": f"{STABLE_ISO_BASE_URL}/{stable_file}",
            "iso_checksum": f"sha256:{stable_sha}",
        },
        "testing": {
            "version": "testing",
            "series": "testing",
            "codename": testing_codename,
            "name": testing_codename.capitalize(),
            "iso_url": f"{TESTING_ISO_BASE_URL}/{testing_file}",
            "iso_checksum": f"sha256:{testing_sha}",
        },
    }


def format_summary(
    previous: dict[str, dict[str, str]] | None,
    updated: dict[str, dict[str, str]],
) -> str:
    lines = ["Automated update of Debian netinst ISO definitions in `debian/releases.json`.", ""]
    lines.append("| Channel | Previous | New | ISO | SHA-256 (prefix) |")
    lines.append("| --- | --- | --- | --- | --- |")
    for channel, label in (("stable", "Stable"), ("testing", "Testing")):
        old_entry = (previous or {}).get(channel, {})
        old_label = (
            f"{old_entry.get('version', '-')} ({old_entry.get('codename', '-')})"
            if old_entry
            else "-"
        )
        new_entry = updated[channel]
        iso_name = new_entry["iso_url"].rsplit("/", 1)[-1]
        short_sha = new_entry["iso_checksum"].removeprefix("sha256:")[:12]
        lines.append(
            f"| {label} | `{old_label}` | `{new_entry['version']}` ({new_entry['name']}) | `{iso_name}` | `{short_sha}` |"
        )
    lines.append("")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--releases-file",
        type=pathlib.Path,
        default=DEFAULT_RELEASES_FILE,
        help="Path to debian/releases.json",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Check for updates without modifying the file (exits 2 if updates are available).",
    )
    parser.add_argument(
        "--summary-file",
        type=pathlib.Path,
        default=None,
        help="Optional path to write a Markdown summary for pull requests.",
    )
    args = parser.parse_args(argv)

    previous: dict[str, dict[str, str]] | None = None
    if args.releases_file.exists():
        previous = json.loads(args.releases_file.read_text(encoding="utf-8"))

    updated = resolve_releases()
    changed = previous != updated

    summary = format_summary(previous, updated)
    if args.summary_file is not None:
        args.summary_file.parent.mkdir(parents=True, exist_ok=True)
        args.summary_file.write_text(summary, encoding="utf-8")

    if not changed:
        print(
            f"Up to date: stable={updated['stable']['version']} ({updated['stable']['codename']}), "
            f"testing={updated['testing']['codename']}"
        )
        return 0

    print(summary)
    if args.check:
        return 2

    args.releases_file.parent.mkdir(parents=True, exist_ok=True)
    args.releases_file.write_text(
        json.dumps(updated, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Updated {args.releases_file}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
