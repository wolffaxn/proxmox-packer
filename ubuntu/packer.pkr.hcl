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
  description = "Proxmox storage pool where downloaded Ubuntu Server ISOs are stored."
}

variable "proxmox_disk_format" {
  type        = string
  default     = "raw"
  description = "Disk image format (raw, qcow2, or vmdk)."
}

variable "template_name_prefix" {
  type        = string
  default     = "ubuntu"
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
  description = "Temporary build user created by Ubuntu autoinstall."
}

variable "ssh_password" {
  type        = string
  sensitive   = true
  description = "Plaintext SSH password matching ssh_password_hash for the temporary build user."
}

variable "ssh_password_hash" {
  type        = string
  sensitive   = true
  description = "SHA-512 password hash for Ubuntu autoinstall (generate via: openssl passwd -6)."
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
    "e<wait>",
    "<down><down><down><end>",
    "<bs><bs><bs><bs><wait>",
    "autoinstall ds=nocloud-net\\;s=http://{{ .HTTPIP }}:{{ .HTTPPort }}/ ---<wait>",
    "<f10><wait>"
  ]

  http_content = {
    "/user-data" = templatefile("http/user-data.pkrtpl.hcl", {
      ssh_username      = var.ssh_username
      ssh_password_hash = var.ssh_password_hash
      ssh_public_key    = var.ssh_public_key
    })
    "/meta-data" = file("http/meta-data")
  }
}

source "proxmox-iso" "lts" {
  proxmox_url              = var.proxmox_url
  username                 = var.proxmox_token_id
  token                    = var.proxmox_token_secret
  insecure_skip_tls_verify = var.proxmox_insecure_skip_tls_verify
  node                     = var.proxmox_node

  vm_name              = "${var.template_name_prefix}-${local.releases.lts.version}-lts-build"
  template_name        = "${var.template_name_prefix}-${local.releases.lts.version}-lts"
  template_description = "Ubuntu ${local.releases.lts.version} LTS (${local.releases.lts.name}) VM template built with Packer"
  os                   = "l26"
  qemu_agent           = true

  boot_iso {
    type             = "scsi"
    iso_url          = local.releases.lts.iso_url
    iso_checksum     = local.releases.lts.iso_checksum
    iso_storage_pool = var.proxmox_iso_storage_pool
    iso_download_pve = true
    unmount          = true
  }

  boot_command = local.boot_command
  boot_wait    = "10s"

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

source "proxmox-iso" "latest" {
  proxmox_url              = var.proxmox_url
  username                 = var.proxmox_token_id
  token                    = var.proxmox_token_secret
  insecure_skip_tls_verify = var.proxmox_insecure_skip_tls_verify
  node                     = var.proxmox_node

  vm_name              = "${var.template_name_prefix}-${local.releases.latest.version}-build"
  template_name        = "${var.template_name_prefix}-${local.releases.latest.version}"
  template_description = "Ubuntu ${local.releases.latest.version} (${local.releases.latest.name}) VM template built with Packer"
  os                   = "l26"
  qemu_agent           = true

  boot_iso {
    type             = "scsi"
    iso_url          = local.releases.latest.iso_url
    iso_checksum     = local.releases.latest.iso_checksum
    iso_storage_pool = var.proxmox_iso_storage_pool
    iso_download_pve = true
    unmount          = true
  }

  boot_command = local.boot_command
  boot_wait    = "10s"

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
  name = "ubuntu"
  sources = [
    "source.proxmox-iso.lts",
    "source.proxmox-iso.latest"
  ]

  provisioner "shell" {
    inline = [
      "while [ ! -f /var/lib/cloud/instance/boot-finished ]; do echo 'Waiting for cloud-init...'; sleep 1; done"
    ]
  }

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
      "sudo rm -f /etc/cloud/cloud.cfg.d/99-installer.cfg /etc/cloud/cloud.cfg.d/subiquity-disable-cloudinit-networking.cfg",
      "sudo rm -f /etc/netplan/00-installer-config.yaml",
      "sudo rm -f /etc/ssh/sshd_config.d/50-cloud-init.conf",
      "sudo rm -f /etc/ssh/ssh_host_*",
      "sudo truncate -s 0 /etc/machine-id",
      "sudo rm -f /var/lib/dbus/machine-id",
      "sudo ln -s /etc/machine-id /var/lib/dbus/machine-id",
      "sudo cloud-init clean --logs",
      "sudo apt-get autoremove -y",
      "sudo apt-get clean",
      "sudo sh -c 'passwd -l \"$1\" && rm -f /etc/sudoers.d/90-cloud-init-users && sync' _ \"$BUILD_USER\""
    ]
  }
}
