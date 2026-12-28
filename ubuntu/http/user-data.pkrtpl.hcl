#cloud-config
autoinstall:
  version: 1
  keyboard:
    layout: us
  locale: en_US
  refresh-installer:
    update: false
  ssh:
    install-server: true
    allow-pw: true
    disable_root: true
    ssh_quiet_keygen: true
    allow_public_ssh_keys: true
  storage:
    layout:
      name: direct
    swap:
      size: 0
  user-data:
    package_upgrade: true
    timezone: Europe/Berlin
    ssh_pwauth: true
    users:
      - name: ${ssh_username}
        groups: [adm, sudo]
        lock_passwd: false
        sudo: ALL=(ALL) NOPASSWD:ALL
        shell: /bin/bash
        passwd: "${ssh_password_hash}"%{ if ssh_public_key != "" }
        ssh_authorized_keys:
          - ${ssh_public_key}%{ endif }
  packages:
    - qemu-guest-agent
    - sudo
    - unzip
    - vim
    - zip
