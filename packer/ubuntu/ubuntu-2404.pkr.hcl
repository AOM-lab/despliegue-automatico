packer {
  required_plugins {
    hyperv  = { version = ">= 1.1.0", source = "github.com/hashicorp/hyperv" }
    vagrant = { version = ">= 1.1.0", source = "github.com/hashicorp/vagrant" }
  }
}

source "hyperv-iso" "ubuntu" {
  vm_name      = "packer-ubuntu-2404"
  iso_url      = "../../Isos/ubuntu-24.04.5-live-server-amd64.iso"
  iso_checksum = "sha256:97f3d7ffb032c3eb3b23d2c8be9cc76e60c2c1f2c0146ba5ba9fe01cafae0fd8"

  generation           = 2
  enable_secure_boot   = true
  secure_boot_template = "MicrosoftUEFICertificateAuthority"
  switch_name          = "Default Switch"

  cpus      = 2
  memory    = 2048
  disk_size = 40960

  http_directory = "http"
  boot_wait      = "5s"
  boot_command = [
    "c<wait>",
    "linux /casper/vmlinuz --- autoinstall ds='nocloud-net;s=http://{{ .HTTPIP }}:{{ .HTTPPort }}/'<enter><wait>",
    "initrd /casper/initrd<enter><wait>",
    "boot<enter>"
  ]

  ssh_username           = "vagrant"
  ssh_password           = "vagrant"
  ssh_timeout            = "45m"
  ssh_handshake_attempts = 200

  shutdown_command = "echo 'vagrant' | sudo -S shutdown -P now"
  output_directory = "output-ubuntu-2404"
}

build {
  sources = ["source.hyperv-iso.ubuntu"]

  provisioner "shell" {
    execute_command = "echo 'vagrant' | {{ .Vars }} sudo -S -E bash '{{ .Path }}'"
    inline = [
      "apt-get update",
      "DEBIAN_FRONTEND=noninteractive apt-get -y upgrade",
      "install -d -m 700 -o vagrant -g vagrant /home/vagrant/.ssh",
      "curl -fsSL https://raw.githubusercontent.com/hashicorp/vagrant/main/keys/vagrant.pub -o /home/vagrant/.ssh/authorized_keys",
      "chmod 600 /home/vagrant/.ssh/authorized_keys",
      "chown vagrant:vagrant /home/vagrant/.ssh/authorized_keys",
      # DHCP: eth0 no devuelve su IP al reconfigurarse (evita que cambie y corte SSH)
      "mkdir -p /etc/systemd/network/10-netplan-eth0.network.d",
      "printf '[DHCPv4]\\nSendRelease=no\\n' > /etc/systemd/network/10-netplan-eth0.network.d/no-release.conf",
      "apt-get -y autoremove",
      "apt-get clean",
      "touch /etc/cloud/cloud-init.disabled",
      "truncate -s 0 /etc/machine-id",
      "rm -f /var/lib/dbus/machine-id"
    ]
  }

  post-processor "vagrant" {
    output = "../../boxes/ubuntu-2404-hyperv.box"
  }
}