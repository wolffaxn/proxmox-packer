# proxmox-packer

[![GitHub last commit (branch)](https://img.shields.io/github/last-commit/wolffaxn/proxmox-packer/main.svg)](https://github.com/wolffaxn/proxmox-packer)

Build cloud-init enabled Ubuntu and Debian VM templates on Proxmox VE using HashiCorp Packer.

This repository tracks and builds:

- **Ubuntu** (`ubuntu/`): latest **LTS** and latest **non-LTS** Server releases backed by [ubuntu/releases.json](ubuntu/releases.json)
- **Debian** (`debian/`): current **stable** and **testing** (weekly `netinst`) releases backed by [debian/releases.json](debian/releases.json)

Proxmox VE downloads the official ISOs directly (`iso_download_pve = true`) and verifies them against their published SHA-256 checksums.

## Prerequisites

- [HashiCorp Packer](https://developer.hashicorp.com/packer) `>= 1.14.0` (or Nix with flakes enabled via `nix develop`)
- A Proxmox VE host with an API token, internet access for ISO downloads, and an ISO-enabled storage pool (default: `local`)

### Development Shell (Nix / NixOS)

On a NixOS VM (or any system with Nix flakes enabled), enter the development shell providing `packer`, `python3`, `openssl`, `openssh`, and `git`:

```sh
nix develop
```

> Note: When running `packer build` from a NixOS VM with `networking.firewall.enable = true`, allow incoming TCP traffic from your Proxmox VM network on Packer's HTTP server port range (`8000-9000`) so Ubuntu autoinstall and Debian preseed can fetch their installer configs.

## Usage

1. Copy the example variables file and fill in your Proxmox and build credentials (`*.pkrvars.hcl` files are gitignored; the same file works for both `ubuntu/` and `debian/`):

   ```sh
   cp variables.example.pkrvars.hcl variables.pkrvars.hcl
   ```

2. Generate a SHA-512 password hash for `ssh_password_hash` matching `ssh_password`:

   ```sh
   openssl passwd -6
   ```

3. Initialize plugins and validate the templates:

   ```sh
   packer init ubuntu/
   packer init debian/
   packer fmt -check -diff -recursive .
   packer validate -var-file=variables.pkrvars.hcl ubuntu/
   packer validate -var-file=variables.pkrvars.hcl debian/
   ```

4. Build Ubuntu templates (latest LTS + latest non-LTS) or target a single channel:

   ```sh
   # Build both latest LTS and latest non-LTS templates
   packer build -var-file=variables.pkrvars.hcl ubuntu/

   # Build only the latest LTS template
   packer build -only=ubuntu.proxmox-iso.lts -var-file=variables.pkrvars.hcl ubuntu/

   # Build only the latest non-LTS template
   packer build -only=ubuntu.proxmox-iso.latest -var-file=variables.pkrvars.hcl ubuntu/
   ```

5. Build Debian templates (current stable + testing) or target a single channel:

   ```sh
   # Build both Debian stable and Debian testing templates
   packer build -var-file=variables.pkrvars.hcl debian/

   # Build only the current Debian stable template
   packer build -only=debian.proxmox-iso.stable -var-file=variables.pkrvars.hcl debian/

   # Build only the Debian testing template
   packer build -only=debian.proxmox-iso.testing -var-file=variables.pkrvars.hcl debian/
   ```

## Keeping Releases Up to Date

Release versions, ISO URLs, and SHA-256 checksums are stored centrally in [ubuntu/releases.json](ubuntu/releases.json) and [debian/releases.json](debian/releases.json).

- **Automated updates:**
  - `.github/workflows/update-ubuntu-releases.yml` runs weekly (and via `workflow_dispatch`), queries Canonical's official release metadata (`changelogs.ubuntu.com/meta-release` and `releases.ubuntu.com/<series>/SHA256SUMS`), validates the template, and opens a PR on changes.
  - `.github/workflows/update-debian-releases.yml` runs weekly (and via `workflow_dispatch`), queries Debian's official `Release` metadata (`deb.debian.org/debian/dists/{stable,testing}/Release`) and `cdimage.debian.org` `SHA256SUMS`, validates the template, and opens a PR on changes.
  > Note: In GitHub repository settings (`Settings → Actions → General → Workflow permissions`), enable **Allow GitHub Actions to create and approve pull requests** so the workflows can open PRs using `GITHUB_TOKEN`.
- **Manual check / update:**

  ```sh
  # Ubuntu
  python3 scripts/update-ubuntu-releases.py --check
  python3 scripts/update-ubuntu-releases.py

  # Debian
  python3 scripts/update-debian-releases.py --check
  python3 scripts/update-debian-releases.py
  ```

## License

This project is licensed under the terms of the [MIT license](LICENSE).
