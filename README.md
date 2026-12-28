# proxmox-packer

[![GitHub last commit (branch)](https://img.shields.io/github/last-commit/wolffaxn/proxmox-packer/main.svg)](https://github.com/wolffaxn/proxmox-packer)

Build cloud-init enabled Ubuntu VM templates on Proxmox VE using HashiCorp Packer.

This repository tracks and builds both the **latest Ubuntu LTS** release and the **latest Ubuntu non-LTS** release from a single shared template (`ubuntu/packer.pkr.hcl`) backed by `ubuntu/releases.json`. Proxmox VE downloads the official Ubuntu Server ISOs directly (`iso_download_pve = true`) and verifies them against their published SHA-256 checksums.

## Prerequisites

- [HashiCorp Packer](https://developer.hashicorp.com/packer) `>= 1.14.0` (or Nix with flakes enabled via `nix develop`)
- A Proxmox VE host with an API token, internet access for ISO downloads, and an ISO-enabled storage pool (default: `local`)

### Development Shell (Nix / NixOS)

On a NixOS VM (or any system with Nix flakes enabled), enter the development shell providing `packer`, `python3`, `openssl`, `openssh`, and `git`:

```sh
nix develop
```

> Note: When running `packer build` from a NixOS VM with `networking.firewall.enable = true`, allow incoming TCP traffic from your Proxmox VM network on Packer's HTTP server port range (`8000-9000`) so Ubuntu autoinstall can fetch `/user-data` and `/meta-data`.

## Usage

1. Copy the example variables file and fill in your Proxmox and build credentials (`*.pkrvars.hcl` files are gitignored):

   ```sh
   cp variables.example.pkrvars.hcl variables.pkrvars.hcl
   ```

2. Generate a SHA-512 password hash for `ssh_password_hash` matching `ssh_password`:

   ```sh
   openssl passwd -6
   ```

3. Initialize plugins and validate the template:

   ```sh
   packer init ubuntu/
   packer fmt -check -diff -recursive .
   packer validate -var-file=variables.pkrvars.hcl ubuntu/
   ```

4. Build both templates (latest LTS + latest non-LTS), or target a single release channel:

   ```sh
   # Build both latest LTS and latest non-LTS templates
   packer build -var-file=variables.pkrvars.hcl ubuntu/

   # Build only the latest LTS template
   packer build -only=ubuntu.proxmox-iso.lts -var-file=variables.pkrvars.hcl ubuntu/

   # Build only the latest non-LTS template
   packer build -only=ubuntu.proxmox-iso.latest -var-file=variables.pkrvars.hcl ubuntu/
   ```

## Keeping Ubuntu Releases Up to Date

Release versions, ISO URLs, and SHA-256 checksums are stored centrally in [ubuntu/releases.json](ubuntu/releases.json).

- **Automated updates:** `.github/workflows/update-ubuntu-releases.yml` runs weekly (and via manual `workflow_dispatch`), queries Canonical's official release metadata (`changelogs.ubuntu.com/meta-release` and `releases.ubuntu.com/<series>/SHA256SUMS`), validates the updated Packer template, and opens a pull request whenever a new LTS point release or non-LTS release is published.
  > Note: In GitHub repository settings (`Settings → Actions → General → Workflow permissions`), enable **Allow GitHub Actions to create and approve pull requests** so the workflow can open PRs using `GITHUB_TOKEN`.
- **Manual check / update:**

  ```sh
  python3 scripts/update-ubuntu-releases.py --check
  python3 scripts/update-ubuntu-releases.py
  ```

## License

This project is licensed under the terms of the [MIT license](LICENSE).
