#!/usr/bin/env python3
"""Fetch the latest Ubuntu Server LTS and non-LTS releases and update ubuntu/releases.json."""

from __future__ import annotations

import argparse
import json
import pathlib
import re
import sys
import urllib.error
import urllib.request
from typing import Any

META_RELEASE_URL = "https://changelogs.ubuntu.com/meta-release"
RELEASES_BASE_URL = "https://releases.ubuntu.com"
DEFAULT_RELEASES_FILE = pathlib.Path(__file__).resolve().parent.parent / "ubuntu" / "releases.json"
USER_AGENT = "proxmox-packer-release-updater/1.0"

VERSION_RE = re.compile(r"^(\d+\.\d+)(?:\.(\d+))?")
ISO_LINE_RE = re.compile(
    r"^([0-9a-f]{64})\s+\*?(ubuntu-(\d+\.\d+(?:\.\d+)?)-live-server-amd64\.iso)$"
)


def fetch_text(url: str, timeout: int = 30) -> str:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read().decode("utf-8")


def version_tuple(ver: str) -> tuple[int, ...]:
    return tuple(int(part) for part in ver.split("."))


def parse_meta_release(text: str) -> list[dict[str, Any]]:
    entries: list[dict[str, Any]] = []
    current: dict[str, str] = {}

    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not line:
            if current:
                entries.append(current)
                current = {}
            continue
        if ":" in line:
            key, val = line.split(":", 1)
            current[key.strip()] = val.strip()
    if current:
        entries.append(current)

    parsed: list[dict[str, Any]] = []
    for entry in entries:
        raw_version = entry.get("Version", "")
        dist = entry.get("Dist", "")
        name = entry.get("Name", "")
        supported = entry.get("Supported", "0") == "1"
        match = VERSION_RE.match(raw_version)
        if not match or not dist:
            continue
        series = match.group(1)
        is_lts = "LTS" in raw_version.upper()
        parsed.append(
            {
                "series": series,
                "series_tuple": version_tuple(series),
                "codename": dist,
                "name": name or dist.capitalize(),
                "is_lts": is_lts,
                "supported": supported,
            }
        )

    parsed.sort(key=lambda item: item["series_tuple"], reverse=True)
    return parsed


def parse_sha256sums(text: str, series: str) -> tuple[str, str, str] | None:
    """Return (version, filename, sha256_hex) for the highest live-server-amd64 ISO."""
    matches: list[tuple[tuple[int, ...], str, str, str]] = []
    for raw_line in text.splitlines():
        m = ISO_LINE_RE.match(raw_line.strip())
        if not m:
            continue
        sha256_hex, filename, ver = m.group(1), m.group(2), m.group(3)
        if ver == series or ver.startswith(f"{series}."):
            matches.append((version_tuple(ver), ver, filename, sha256_hex))
    if not matches:
        return None
    matches.sort(key=lambda item: item[0], reverse=True)
    _, ver, filename, sha256_hex = matches[0]
    return ver, filename, sha256_hex


def resolve_channel(
    candidates: list[dict[str, Any]],
    *,
    is_lts: bool,
    fetcher=fetch_text,
) -> dict[str, str]:
    filtered = [c for c in candidates if c["is_lts"] is is_lts]
    # Prefer officially supported releases first, falling back if a brand-new release
    # is already published on releases.ubuntu.com before meta-release flips Supported=1.
    ordered = [c for c in filtered if c["supported"]] + [
        c for c in filtered if not c["supported"]
    ]

    for candidate in ordered:
        series = candidate["series"]
        sums_url = f"{RELEASES_BASE_URL}/{series}/SHA256SUMS"
        try:
            sums_text = fetcher(sums_url)
        except urllib.error.HTTPError as err:
            if err.code == 404:
                continue
            raise
        iso_info = parse_sha256sums(sums_text, series)
        if iso_info is None:
            continue
        ver, filename, sha256_hex = iso_info
        return {
            "version": ver,
            "series": series,
            "codename": candidate["codename"],
            "name": candidate["name"],
            "iso_url": f"{RELEASES_BASE_URL}/{series}/{filename}",
            "iso_checksum": f"sha256:{sha256_hex}",
        }

    label = "LTS" if is_lts else "non-LTS"
    raise RuntimeError(f"Could not find a published Ubuntu Server {label} ISO on {RELEASES_BASE_URL}")


def resolve_releases(fetcher=fetch_text) -> dict[str, dict[str, str]]:
    meta_text = fetcher(META_RELEASE_URL)
    candidates = parse_meta_release(meta_text)
    return {
        "lts": resolve_channel(candidates, is_lts=True, fetcher=fetcher),
        "latest": resolve_channel(candidates, is_lts=False, fetcher=fetcher),
    }


def format_summary(
    previous: dict[str, dict[str, str]] | None,
    updated: dict[str, dict[str, str]],
) -> str:
    lines = ["Automated update of Ubuntu Server ISO definitions in `ubuntu/releases.json`.", ""]
    lines.append("| Channel | Previous | New | ISO |")
    lines.append("| --- | --- | --- | --- |")
    for channel, label in (("lts", "LTS"), ("latest", "Latest (non-LTS)")):
        old_ver = (previous or {}).get(channel, {}).get("version", "-")
        new_entry = updated[channel]
        iso_name = new_entry["iso_url"].rsplit("/", 1)[-1]
        lines.append(
            f"| {label} | `{old_ver}` | `{new_entry['version']}` ({new_entry['name']}) | `{iso_name}` |"
        )
    lines.append("")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--releases-file",
        type=pathlib.Path,
        default=DEFAULT_RELEASES_FILE,
        help="Path to ubuntu/releases.json",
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
            f"Up to date: LTS={updated['lts']['version']}, latest={updated['latest']['version']}"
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
