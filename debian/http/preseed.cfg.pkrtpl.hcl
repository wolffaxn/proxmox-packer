# Localization & Keyboard
d-i debian-installer/language string en
d-i debian-installer/country string DE
d-i debian-installer/locale string en_US.UTF-8
d-i keyboard-configuration/xkb-keymap select us

# Network Configuration
d-i netcfg/choose_interface select auto
d-i netcfg/get_hostname string debian
d-i netcfg/get_domain string local
d-i netcfg/wireless_wep string

# Mirror Settings
d-i mirror/country string manual
d-i mirror/http/hostname string deb.debian.org
d-i mirror/http/directory string /debian
d-i mirror/http/proxy string

# Account Setup (Temporary build user; password locked during template cleanup)
d-i passwd/root-login boolean false
d-i passwd/user-fullname string ${ssh_username}
d-i passwd/username string ${ssh_username}
d-i passwd/user-password-crypted password ${ssh_password_hash}
d-i passwd/user-default-groups string sudo
d-i user-setup/allow-password-weak boolean true
d-i user-setup/encrypt-home boolean false

# Clock & Timezone
d-i clock-setup/utc boolean true
d-i time/zone string Europe/Berlin
d-i clock-setup/ntp boolean true

# Partitioning (single root partition without swap so cloud-init growpart can expand /)
d-i partman-auto/disk string /dev/vda
d-i partman-auto/method string regular
d-i partman-auto/expert_recipe string \
  boot-root :: \
    1000 50 -1 ext4 \
      $primary{ } $bootable{ } \
      method{ format } format{ } \
      use_filesystem{ } filesystem{ ext4 } \
      mountpoint{ / } \
    .
d-i partman-basicfilesystems/no_swap boolean false
d-i partman-partitioning/confirm_write_new_label boolean true
d-i partman/choose_partition select finish
d-i partman/confirm boolean true
d-i partman/confirm_nooverwrite boolean true

# APT & Package Selection
d-i apt-setup/cdrom/set-first boolean false
d-i apt-setup/cdrom/set-next boolean false
d-i apt-setup/cdrom/set-failed boolean false
tasksel tasksel/first multiselect standard, ssh-server
d-i pkgsel/include string cloud-init cloud-guest-utils openssh-server qemu-guest-agent sudo unzip vim zip
d-i pkgsel/upgrade select full-upgrade
popularity-contest popularity-contest/participate boolean false

# Bootloader
d-i grub-installer/only_debian boolean true
d-i grub-installer/with_other_os boolean true
d-i grub-installer/bootdev string /dev/vda

# Temporary passwordless sudo (and optional SSH key) for Packer provisioning
d-i preseed/late_command string \
  echo '${ssh_username} ALL=(ALL) NOPASSWD:ALL' > /target/etc/sudoers.d/90-packer-build; \
  in-target chmod 0440 /etc/sudoers.d/90-packer-build%{ if ssh_public_key != "" }; \
  in-target mkdir -p /home/${ssh_username}/.ssh; \
  echo '${ssh_public_key}' > /target/home/${ssh_username}/.ssh/authorized_keys; \
  in-target chown -R ${ssh_username}:${ssh_username} /home/${ssh_username}/.ssh; \
  in-target chmod 0700 /home/${ssh_username}/.ssh; \
  in-target chmod 0600 /home/${ssh_username}/.ssh/authorized_keys%{ endif }

# Finish Installation
d-i finish-install/reboot_in_progress note
