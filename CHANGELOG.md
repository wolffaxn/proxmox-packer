# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-01-29

### Added

- Packer HCL2 template (`ubuntu/packer.pkr.hcl`) targeting Packer `>= 1.14.0` and `github.com/hashicorp/proxmox >= 1.2.3` with separate `lts` and `latest` `proxmox-iso` sources in a shared `ubuntu` build.
- Central Ubuntu release metadata (`ubuntu/releases.json`) tracking the latest Ubuntu Server LTS (`26.04.1`) and latest non-LTS (`26.10`) releases with direct Proxmox ISO downloads (`iso_download_pve = true`) and SHA-256 verification.
- Parameterized Ubuntu Subiquity `#cloud-config` autoinstall template (`ubuntu/http/user-data.pkrtpl.hcl`) and `ubuntu/http/meta-data` served over Packer `http_content`, plus Proxmox VE cloud-init datasource config (`ubuntu/files/99-pve.cfg`).
- Sanitized example variable definitions (`variables.example.pkrvars.hcl`) and `.gitignore` rules excluding local `*.pkrvars.hcl` credential files.
- Stdlib Python 3 release updater (`scripts/update-ubuntu-releases.py`) resolving the latest Ubuntu Server LTS and non-LTS ISOs and SHA-256 checksums from official Canonical metadata.
- Nix flake (`flake.nix`) defining `devShells.default` (`packer`, `python3`, `openssl`, `openssh`, `git`) for NixOS VMs and macOS (`x86_64-linux`, `aarch64-linux`, `aarch64-darwin`).
- GitHub Actions workflows for Packer formatting/validation (`.github/workflows/packer-validate.yml`) and weekly automated Ubuntu release update PRs (`.github/workflows/update-ubuntu-releases.yml`), plus `.github/dependabot.yml`, `README.md`, `LICENSE`, `AGENTS.md`, and `.github/CODEOWNERS`.

### Security

- Provisioning cleanup locks the temporary build user's password, removes installer cloud-init/netplan/SSH password-auth configs and temporary `NOPASSWD` sudoers rules, removes SSH host keys, resets `/etc/machine-id`, and runs `cloud-init clean --logs`.
- Hardened GitHub Actions workflows with least-privilege `permissions`, `persist-credentials: false`, actions pinned to 40-character commit SHAs, and a 7-day Dependabot cooldown.

[Unreleased]: https://github.com/wolffaxn/proxmox-packer/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/wolffaxn/proxmox-packer/releases/tag/v0.1.0
