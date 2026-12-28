# AGENTS.md

## Project Overview

`proxmox-packer` defines HashiCorp Packer templates and cloud-init autoinstall configurations for building both the latest **Ubuntu LTS** and latest **Ubuntu non-LTS** VM templates on Proxmox VE.

- **Primary tooling:** HashiCorp Packer HCL2 (`>= 1.14.0`) with the `github.com/hashicorp/proxmox` plugin (`>= 1.2.3`)
- **Release management:** Central `ubuntu/releases.json` (read via `jsondecode(file(...))`), updated by `scripts/update-ubuntu-releases.py` (Python 3 stdlib) from official Canonical metadata; Proxmox downloads ISOs directly (`iso_download_pve = true`) with verified SHA-256 checksums
- **Guest provisioning:** Parameterized Ubuntu Subiquity autoinstall (`#cloud-config`) via `http_content` + `templatefile()` and Proxmox VE cloud-init datasource config
- **Build / Dev environment:** Nix flake (`flake.nix`) providing `devShells.default` (`packer`, `python3`, `openssl`, `openssh`, `git` with `allowUnfree = true` for Packer's BSL license) for NixOS VMs and macOS, or Packer CLI and Python 3 directly (`.gitignore` ignores `.direnv`, `result`, `ubuntu/output`, and `*.pkrvars.hcl`)
- **CI/CD:** `.github/workflows/packer-validate.yml` validates release JSON, updater script syntax, `packer fmt`, and `packer validate`; `.github/workflows/update-ubuntu-releases.yml` checks weekly for new Ubuntu LTS/non-LTS releases and opens update PRs; Dependabot updates GitHub Actions weekly with a 7-day cooldown

## Repository Structure

- `README.md` — Project overview, prerequisites, Packer build commands, and release-update documentation
- `CHANGELOG.md` — Release history following Keep a Changelog and Semantic Versioning
- `LICENSE` — MIT license
- `flake.nix` — Nix flake defining `devShells.default` (`packer`, `python3`, `openssl`, `openssh`, `git`) for `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin`
- `.gitignore` — Ignores `.direnv`, `result`, `ubuntu/output`, and real `*.pkrvars.hcl` files (keeps `*.example.pkrvars.hcl`)
- `.github/CODEOWNERS` — Default code owner (`* @wolffaxn`)
- `.github/dependabot.yml` — Weekly Dependabot config for `github-actions` with a 7-day cooldown
- `.github/workflows/packer-validate.yml` — CI formatting, release metadata, and Packer validation workflow
- `.github/workflows/update-ubuntu-releases.yml` — Scheduled/manual workflow that updates `ubuntu/releases.json` and opens a PR
- `scripts/update-ubuntu-releases.py` — Stdlib Python 3 script resolving latest LTS and non-LTS Ubuntu Server ISOs + SHA-256 checksums
- `variables.example.pkrvars.hcl` — Sanitized example variable definitions used for local setup and CI validation
- `ubuntu/releases.json` — Single source of truth for current `lts` and `latest` Ubuntu release metadata, ISO URLs, and SHA-256 checksums
- `ubuntu/packer.pkr.hcl` — Packer HCL2 template defining `source "proxmox-iso" "lts"` and `source "proxmox-iso" "latest"` in a shared `build "ubuntu"`
- `ubuntu/http/user-data.pkrtpl.hcl` — Parameterized Ubuntu Subiquity `#cloud-config` autoinstall template rendered via `templatefile()`
- `ubuntu/http/meta-data` — Empty NoCloud metadata file required alongside `user-data`
- `ubuntu/files/99-pve.cfg` — Proxmox VE cloud-init datasource config (`datasource_list: [ConfigDrive, NoCloud]`) uploaded during provisioning

## Build, Run & Verification Commands

All commands can be run from the repository root (`ubuntu/packer.pkr.hcl` resolves local assets via `${path.root}`):

```sh
# Enter Nix development shell (NixOS VM / macOS with Nix flakes)
nix develop

# Install required Packer plugins (github.com/hashicorp/proxmox)
packer init ubuntu/

# Check HCL2 formatting across the repository
packer fmt -check -diff -recursive .

# Validate template syntax and variable wiring using the example vars file
packer validate -var-file=variables.example.pkrvars.hcl ubuntu/

# Build both latest LTS and latest non-LTS templates (requires reachable Proxmox API)
packer build -var-file=variables.pkrvars.hcl ubuntu/

# Build a single release channel
packer build -only=ubuntu.proxmox-iso.lts -var-file=variables.pkrvars.hcl ubuntu/
packer build -only=ubuntu.proxmox-iso.latest -var-file=variables.pkrvars.hcl ubuntu/

# Check or update Ubuntu LTS / non-LTS versions in ubuntu/releases.json
python3 scripts/update-ubuntu-releases.py --check
python3 scripts/update-ubuntu-releases.py
```

## Conventions & Important Details

- **Release single source of truth:** Keep Ubuntu LTS and non-LTS versions, ISO URLs, and SHA-256 checksums strictly in `ubuntu/releases.json`; do not hardcode Ubuntu version numbers or ISO URLs in `ubuntu/packer.pkr.hcl` or `variables.example.pkrvars.hcl`.
- **Template layout:** Keep OS-specific Packer templates, `releases.json`, `http/` autoinstall templates, and `files/` provisioning assets grouped under their OS directory (e.g., `ubuntu/`). Note that Packer's `file()` / `templatefile()` resolve relative to `path.root`, while `provisioner "file"` uses `${path.root}/...`.
- **NoCloud HTTP pair:** `ubuntu/http/meta-data` must remain present (even when empty) alongside `ubuntu/http/user-data.pkrtpl.hcl` so Packer's `http_content` serves both `/user-data` and `/meta-data` for `ds=nocloud-net`.
- **Secrets handling:** Real `*.pkrvars.hcl` files are gitignored; keep all tracked examples sanitized in `variables.example.pkrvars.hcl` and never hardcode Proxmox tokens, passwords, or password hashes in templates.
- **Template hardening:** The build provisioner installs `99-pve.cfg`, removes installer cloud-init/netplan/SSH configs, locks the temporary build user's password and removes its temporary NOPASSWD sudoers file, regenerates machine-id/SSH host keys on clone, and runs `cloud-init clean --logs`.
- **GitHub Actions pinning:** Pin third-party actions in `.github/workflows/*` to full 40-character commit SHAs with version comments and least-privilege `permissions`.
- **Commit messages:** Existing history uses short, lowercase, imperative English summaries (e.g., `add cloud config`, `initial setup`).

## Agent Guidelines

- Keep changes minimal, idiomatic HCL2 / YAML / Python, and scoped to the requested task.
- Never hardcode or commit live Proxmox credentials; use sensitive Packer variables, `PKR_VAR_*` environment variables, or gitignored `*.pkrvars.hcl` files.
- After editing Packer files, run `packer fmt -check -diff -recursive .` and `packer validate -var-file=variables.example.pkrvars.hcl ubuntu/` when `packer` is available; do not run `packer build` against a live Proxmox host unless explicitly requested.
- Keep `AGENTS.md` updated whenever new OS templates, Terraform configurations, build scripts, or CI workflows are added.
