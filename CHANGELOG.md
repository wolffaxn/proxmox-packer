# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-12-31

### Added

- Debian Packer HCL2 template (`debian/packer.pkr.hcl`) with separate `stable` and `testing` `proxmox-iso` sources in a shared `debian` build.
- Central Debian release metadata (`debian/releases.json`) tracking Debian stable (`13.8.0` Trixie) and weekly testing (`forky`) `netinst` ISOs with direct Proxmox downloads (`iso_download_pve = true`) and verified SHA-256 checksums.
- Parameterized Debian preseed template (`debian/http/preseed.cfg.pkrtpl.hcl`) with a swapless single-partition layout (`cloud-init`, `cloud-guest-utils`, `qemu-guest-agent`), Proxmox VE cloud-init datasource config (`debian/files/99-pve.cfg`), and template cleanup/hardening provisioners.
- Stdlib Python 3 Debian release updater (`scripts/update-debian-releases.py`) and weekly GitHub Actions workflow (`.github/workflows/update-debian-releases.yml`) opening automated update PRs for `debian/releases.json`.

### Changed

- Left `template_name_prefix` commented out in `variables.example.pkrvars.hcl` so the shared variable file works across both `ubuntu/` and `debian/` using each template's default prefix.
- Extended `.github/workflows/packer-validate.yml` to validate both Ubuntu and Debian Packer templates, release JSON files, and updater scripts.
- Updated `.gitignore` to ignore `debian/output` and Python bytecode (`__pycache__/`, `*.py[cod]`), and documented Debian workflows in `README.md` and `AGENTS.md`.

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

[Unreleased]: https://github.com/wolffaxn/proxmox-packer/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/wolffaxn/proxmox-packer/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/wolffaxn/proxmox-packer/releases/tag/v0.1.0
