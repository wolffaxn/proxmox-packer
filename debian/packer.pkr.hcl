packer {
  required_version = ">= 1.14.0"

  required_plugins {
    proxmox = {
      version = ">= 1.2.3"
      source  = "github.com/hashicorp/proxmox"
    }
  }
}

variable "proxmox_url" {
  type        = string
  description = "Proxmox VE API URL (e.g. https://192.168.0.100:8006/api2/json)."
}

variable "proxmox_node" {
  type        = string
  description = "Target Proxmox VE node name."
}

variable "proxmox_token_id" {
  type        = string
  description = "Proxmox VE API token ID (e.g. packer@pve!packer-token)."
}

variable "proxmox_token_secret" {
  type        = string
  sensitive   = true
  description = "Proxmox VE API token secret."
}

variable "proxmox_insecure_skip_tls_verify" {
  type        = bool
  default     = false
  description = "Skip TLS certificate verification for the Proxmox VE API."
}

variable "proxmox_storage_pool" {
  type        = string
  default     = "local-lvm"
  description = "Proxmox storage pool for VM disks and the Cloud-Init drive."
}

variable "proxmox_iso_storage_pool" {
  type        = string
  default     = "local"
  description = "Proxmox storage pool where downloaded Debian netinst ISOs are stored."
}

variable "proxmox_disk_format" {
  type        = string
  default     = "raw"
  description = "Disk image format (raw, qcow2, or vmdk)."
}

variable "template_name_prefix" {
  type        = string
  default     = "debian"
  description = "Prefix used for temporary build VMs and resulting Proxmox VM templates."
}

variable "vm_cores" {
  type        = number
  default     = 1
  description = "Number of CPU cores allocated to the VM."
}

variable "vm_sockets" {
  type        = number
  default     = 1
  description = "Number of CPU sockets allocated to the VM."
}

variable "vm_memory" {
  type        = number
  default     = 2048
  description = "Memory in MiB allocated to the VM."
}

variable "vm_disk_size" {
  type        = string
  default     = "16G"
  description = "Root disk size for the VM."
}

variable "vm_network_bridge" {
  type        = string
  default     = "vmbr0"
  description = "Proxmox network bridge attached to the VM."
}

variable "ssh_username" {
  type        = string
  default     = "admin"
  description = "Temporary build user created by Debian preseed."
}

variable "ssh_password" {
  type        = string
  sensitive   = true
  description = "Plaintext SSH password matching ssh_password_hash for the temporary build user."
}

variable "ssh_password_hash" {
  type        = string
  sensitive   = true
  description = "SHA-512 password hash for Debian preseed (generate via: openssl passwd -6)."
}

variable "ssh_public_key" {
  type        = string
  default     = ""
  description = "Optional SSH public key authorized for the build user during installation."
}

locals {
  releases = jsondecode(file("releases.json"))

  boot_command = [
    "<esc><wait>",
    "auto ",
    "preseed/url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg ",
    "locale=en_US.UTF-8 ",
    "keymap=us ",
    "netcfg/get_hostname=debian ",
    "netcfg/get_domain=local ",
    "interface=auto ",
    "priority=critical ",
    "--- quiet<enter>"
  ]

  http_content = {
    "/preseed.cfg" = templatefile("http/preseed.cfg.pkrtpl.hcl", {
      ssh_username      = var.ssh_username
      ssh_password_hash = var.ssh_password_hash
      ssh_public_key    = var.ssh_public_key
    })
  }
}

source "proxmox-iso" "stable" {
  proxmox_url              = var.proxmox_url
  username                 = var.proxmox_token_id
  token                    = var.proxmox_token_secret
  insecure_skip_tls_verify = var.proxmox_insecure_skip_tls_verify
  node                     = var.proxmox_node

  vm_name              = "${var.template_name_prefix}-${local.releases.stable.version}-build"
  template_name        = "${var.template_name_prefix}-${local.releases.stable.version}"
  template_description = "Debian ${local.releases.stable.version} (${local.releases.stable.name}) VM template built with Packer"
  os                   = "l26"
  qemu_agent           = true

  boot_iso {
    type             = "scsi"
    iso_url          = local.releases.stable.iso_url
    iso_checksum     = local.releases.stable.iso_checksum
    iso_storage_pool = var.proxmox_iso_storage_pool
    iso_download_pve = true
    unmount          = true
  }

  boot_command = local.boot_command
  boot_wait    = "5s"

  cores           = var.vm_cores
  sockets         = var.vm_sockets
  memory          = var.vm_memory
  scsi_controller = "virtio-scsi-single"

  disks {
    disk_size    = var.vm_disk_size
    format       = var.proxmox_disk_format
    storage_pool = var.proxmox_storage_pool
    type         = "virtio"
  }

  network_adapters {
    model    = "virtio"
    bridge   = var.vm_network_bridge
    firewall = false
  }

  cloud_init              = true
  cloud_init_storage_pool = var.proxmox_storage_pool
  http_content            = local.http_content

  ssh_username           = var.ssh_username
  ssh_password           = var.ssh_password
  ssh_handshake_attempts = 15
  ssh_pty                = true
  ssh_timeout            = "30m"
}

source "proxmox-iso" "testing" {
  proxmox_url              = var.proxmox_url
  username                 = var.proxmox_token_id
  token                    = var.proxmox_token_secret
  insecure_skip_tls_verify = var.proxmox_insecure_skip_tls_verify
  node                     = var.proxmox_node

  vm_name              = "${var.template_name_prefix}-${local.releases.testing.codename}-testing-build"
  template_name        = "${var.template_name_prefix}-${local.releases.testing.codename}-testing"
  template_description = "Debian testing (${local.releases.testing.name}) VM template built with Packer"
  os                   = "l26"
  qemu_agent           = true

  boot_iso {
    type             = "scsi"
    iso_url          = local.releases.testing.iso_url
    iso_checksum     = local.releases.testing.iso_checksum
    iso_storage_pool = var.proxmox_iso_storage_pool
    iso_download_pve = true
    unmount          = true
  }

  boot_command = local.boot_command
  boot_wait    = "5s"

  cores           = var.vm_cores
  sockets         = var.vm_sockets
  memory          = var.vm_memory
  scsi_controller = "virtio-scsi-single"

  disks {
    disk_size    = var.vm_disk_size
    format       = var.proxmox_disk_format
    storage_pool = var.proxmox_storage_pool
    type         = "virtio"
  }

  network_adapters {
    model    = "virtio"
    bridge   = var.vm_network_bridge
    firewall = false
  }

  cloud_init              = true
  cloud_init_storage_pool = var.proxmox_storage_pool
  http_content            = local.http_content

  ssh_username           = var.ssh_username
  ssh_password           = var.ssh_password
  ssh_handshake_attempts = 15
  ssh_pty                = true
  ssh_timeout            = "30m"
}

build {
  name = "debian"
  sources = [
    "source.proxmox-iso.stable",
    "source.proxmox-iso.testing"
  ]

  provisioner "file" {
    source      = "${path.root}/files/99-pve.cfg"
    destination = "/tmp/99-pve.cfg"
  }

  provisioner "shell" {
    environment_vars = [
      "BUILD_USER=${var.ssh_username}"
    ]
    inline = [
      "sudo install -o root -g root -m 0644 /tmp/99-pve.cfg /etc/cloud/cloud.cfg.d/99-pve.cfg",
      "rm -f /tmp/99-pve.cfg",
      "sudo systemctl enable qemu-guest-agent",
      "sudo sed -i '/^deb cdrom:/d' /etc/apt/sources.list || true",
      "printf 'source /etc/network/interfaces.d/*\\n\\nauto lo\\niface lo inet loopback\\n' | sudo tee /etc/network/interfaces >/dev/null",
      "sudo rm -f /etc/ssh/ssh_host_*",
      "sudo truncate -s 0 /etc/machine-id",
      "sudo rm -f /var/lib/dbus/machine-id",
      "sudo ln -s /etc/machine-id /var/lib/dbus/machine-id",
      "sudo cloud-init clean --logs",
      "sudo apt-get autoremove -y",
      "sudo apt-get clean",
      "sudo sh -c 'passwd -l \"$1\" && rm -f /etc/sudoers.d/90-packer-build && sync' _ \"$BUILD_USER\""
    ]
  }
}
