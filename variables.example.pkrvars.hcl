# Copy this file to variables.pkrvars.hcl and fill in your environment values.
# Real *.pkrvars.hcl files are gitignored to avoid committing credentials.
# OS versions and ISOs are managed centrally in ubuntu/releases.json and debian/releases.json.

proxmox_url                      = "https://192.168.0.100:8006/api2/json"
proxmox_node                     = "pve01"
proxmox_token_id                 = "packer@pve!packer-token"
proxmox_token_secret             = "00000000-0000-0000-0000-000000000000"
proxmox_insecure_skip_tls_verify = false
proxmox_storage_pool             = "local-ssd"
proxmox_iso_storage_pool         = "local"
proxmox_disk_format              = "raw"

# Optional override (defaults to "ubuntu" in ubuntu/ and "debian" in debian/)
# template_name_prefix = "ubuntu"

# Temporary build credentials (password is locked during template cleanup)
# Generate ssh_password_hash with: openssl passwd -6
ssh_username      = "admin"
ssh_password      = "replace-with-build-password"
ssh_password_hash = "$6$replace-with-openssl-passwd-6-hash"
ssh_public_key    = ""
