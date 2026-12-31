# AGENTS.md

## Project Overview

`proxmox-packer` defines HashiCorp Packer templates and unattended installer/cloud-init configurations for building **Ubuntu** (latest LTS + latest non-LTS) and **Debian** (current stable + testing) VM templates on Proxmox VE.

- **Primary tooling:** HashiCorp Packer HCL2 (`>= 1.14.0`) with the `github.com/hashicorp/proxmox` plugin (`>= 1.2.3`)
- **Release management:** Central `ubuntu/releases.json` and `debian/releases.json` (read via `jsondecode(file(...))`), updated by `scripts/update-ubuntu-releases.py` and `scripts/update-debian-releases.py` (Python 3 stdlib) from official Canonical and Debian metadata; Proxmox downloads ISOs directly (`iso_download_pve = true`) with verified SHA-256 checksums
- **Guest provisioning:** Parameterized Ubuntu Subiquity autoinstall (`#cloud-config`) and Debian preseed (`preseed.cfg`) via `http_content` + `templatefile()`, plus Proxmox VE cloud-init datasource config (`99-pve.cfg`)
- **Build / Dev environment:** Nix flake (`flake.nix`) providing `devShells.default` (`packer`, `python3`, `openssl`, `openssh`, `git` with `allowUnfree = true` for Packer's BSL license) for NixOS VMs and macOS, or Packer CLI and Python 3 directly (`.gitignore` ignores `.direnv`, `result`, `ubuntu/output`, `debian/output`, `__pycache__/`, `*.py[cod]`, and `*.pkrvars.hcl`)
- **CI/CD:** `.github/workflows/packer-validate.yml` validates release JSONs, updater script syntax, `packer fmt`, and `packer validate` for both `ubuntu/` and `debian/`; `.github/workflows/update-ubuntu-releases.yml` and `.github/workflows/update-debian-releases.yml` check weekly for new releases and open update PRs; Dependabot updates GitHub Actions weekly with a 7-day cooldown

## Repository Structure

- `README.md` — Project overview, prerequisites, Packer build commands, and release-update documentation
- `CHANGELOG.md` — Release history following Keep a Changelog and Semantic Versioning
- `LICENSE` — MIT license
- `flake.nix` — Nix flake defining `devShells.default` (`packer`, `python3`, `openssl`, `openssh`, `git`) for `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin`
- `.gitignore` — Ignores `.direnv`, `result`, `ubuntu/output`, `debian/output`, Python bytecode, and real `*.pkrvars.hcl` files (keeps `*.example.pkrvars.hcl`)
- `.github/CODEOWNERS` — Default code owner (`* @wolffaxn`)
- `.github/dependabot.yml` — Weekly Dependabot config for `github-actions` with a 7-day cooldown
- `.github/workflows/packer-validate.yml` — CI formatting, release metadata, and Packer validation workflow for Ubuntu and Debian
- `.github/workflows/update-ubuntu-releases.yml` — Scheduled/manual workflow that updates `ubuntu/releases.json` and opens a PR
- `.github/workflows/update-debian-releases.yml` — Scheduled/manual workflow that updates `debian/releases.json` and opens a PR
- `scripts/update-ubuntu-releases.py` — Stdlib Python 3 script resolving latest LTS and non-LTS Ubuntu Server ISOs + SHA-256 checksums
- `scripts/update-debian-releases.py` — Stdlib Python 3 script resolving current Debian stable and weekly testing `netinst` ISOs + SHA-256 checksums
- `variables.example.pkrvars.hcl` — Sanitized shared example variable definitions used for local setup and CI validation across `ubuntu/` and `debian/`
- `ubuntu/` — Ubuntu Packer template (`packer.pkr.hcl` with `lts` and `latest` sources), `releases.json`, `http/user-data.pkrtpl.hcl`, `http/meta-data`, and `files/99-pve.cfg`
- `debian/` — Debian Packer template (`packer.pkr.hcl` with `stable` and `testing` sources), `releases.json`, `http/preseed.cfg.pkrtpl.hcl`, and `files/99-pve.cfg`

## Build, Run & Verification Commands

All commands can be run from the repository root:

```sh
# Enter Nix development shell (NixOS VM / macOS with Nix flakes)
nix develop

# Install required Packer plugins (github.com/hashicorp/proxmox)
packer init ubuntu/
packer init debian/

# Check HCL2 formatting across the repository
packer fmt -check -diff -recursive .

# Validate template syntax and variable wiring using the example vars file
packer validate -var-file=variables.example.pkrvars.hcl ubuntu/
packer validate -var-file=variables.example.pkrvars.hcl debian/

# Build Ubuntu templates (both channels or single channel)
packer build -var-file=variables.pkrvars.hcl ubuntu/
packer build -only=ubuntu.proxmox-iso.lts -var-file=variables.pkrvars.hcl ubuntu/
packer build -only=ubuntu.proxmox-iso.latest -var-file=variables.pkrvars.hcl ubuntu/

# Build Debian templates (both channels or single channel)
packer build -var-file=variables.pkrvars.hcl debian/
packer build -only=debian.proxmox-iso.stable -var-file=variables.pkrvars.hcl debian/
packer build -only=debian.proxmox-iso.testing -var-file=variables.pkrvars.hcl debian/

# Check or update Ubuntu / Debian release metadata
python3 scripts/update-ubuntu-releases.py --check
python3 scripts/update-ubuntu-releases.py
python3 scripts/update-debian-releases.py --check
python3 scripts/update-debian-releases.py
```

## Conventions & Important Details

- **Release single source of truth:** Keep Ubuntu and Debian versions, ISO URLs, and SHA-256 checksums strictly in `ubuntu/releases.json` and `debian/releases.json`; do not hardcode OS version numbers or ISO URLs in `*.pkr.hcl` or `variables.example.pkrvars.hcl`.
- **Template layout:** Keep OS-specific Packer templates, `releases.json`, `http/` installer templates, and `files/` provisioning assets grouped under their OS directory (`ubuntu/`, `debian/`). Note that Packer's `file()` / `templatefile()` resolve relative to `path.root`, while `provisioner "file"` uses `${path.root}/...`.
- **Shared variable file:** `variables.example.pkrvars.hcl` (and local `variables.pkrvars.hcl`) is shared across `ubuntu/` and `debian/`; keep `template_name_prefix` defaulted per OS template (`"ubuntu"` / `"debian"`) rather than hardcoded in the shared var file.
- **NoCloud HTTP pair (Ubuntu):** `ubuntu/http/meta-data` must remain present (even when empty) alongside `ubuntu/http/user-data.pkrtpl.hcl` so Packer's `http_content` serves both `/user-data` and `/meta-data` for `ds=nocloud-net`.
- **Debian preseed & cloud-init:** `debian/http/preseed.cfg.pkrtpl.hcl` installs `cloud-init`, `cloud-guest-utils`, and `qemu-guest-agent` on a single swapless root partition so Proxmox cloud-init can expand `/` on clone; the cleanup provisioner resets `/etc/network/interfaces` to loopback + `source /etc/network/interfaces.d/*` so cloud-init controls networking cleanly.
- **Secrets handling:** Real `*.pkrvars.hcl` files are gitignored; keep all tracked examples sanitized in `variables.example.pkrvars.hcl` and never hardcode Proxmox tokens, passwords, or password hashes in templates.
- **Template hardening:** Both build provisioners install `99-pve.cfg`, clean installer/network/SSH configs, lock the temporary build user's password and remove its temporary NOPASSWD sudoers file, regenerate machine-id/SSH host keys on clone, and run `cloud-init clean --logs`.
- **GitHub Actions pinning:** Pin third-party actions in `.github/workflows/*` to full 40-character commit SHAs with version comments and least-privilege `permissions`.
- **Commit messages:** Recent history uses single-line English Conventional Commits (e.g., `feat(ubuntu): ...`, `ci(github): ...`).

## Agent Guidelines

- Keep changes minimal, idiomatic HCL2 / YAML / Python, and scoped to the requested task.
- Never hardcode or commit live Proxmox credentials; use sensitive Packer variables, `PKR_VAR_*` environment variables, or gitignored `*.pkrvars.hcl` files.
- After editing Packer files, run `packer fmt -check -diff -recursive .` and `packer validate -var-file=variables.example.pkrvars.hcl` on affected OS directories (`ubuntu/`, `debian/`) when `packer` is available; do not run `packer build` against a live Proxmox host unless explicitly requested.
- Keep `AGENTS.md` updated whenever new OS templates, Terraform configurations, build scripts, or CI workflows are added.
