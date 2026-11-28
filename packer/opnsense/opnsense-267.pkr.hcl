packer {
  required_plugins {
    hyperv = { version = ">= 1.1.0", source = "github.com/hashicorp/hyperv" }
  }
}

source "hyperv-iso" "opnsense" {
  vm_name      = "packer-opnsense-267"
  iso_url      = "../../Isos/OPNsense-26.7-dvd-amd64.iso"
  iso_checksum = "sha256:1efd5dc9fa12a1f93571183fe5e3823e22e332872de8417fafb5e4e4d48d5dcd"

  # Gen2 sin Secure Boot (lo exige OPNsense en Hyper-V)
  generation         = 2
  enable_secure_boot = false
  # Disco primero: vacio arranca la ISO; instalado arranca el sistema
  first_boot_device = "SCSI:0:0"
  boot_order        = ["SCSI:0:0", "SCSI:0:1"]
  switch_name       = "Default Switch"

  # 1 CPU: fallo de la 26.7 con varios procesadores en Hyper-V
  cpus      = 1
  memory    = 3072
  disk_size = 20480

  http_directory = "http"
  boot_wait      = "3m"
  boot_command = [
    # Sistema en vivo: entrar como root y abrir el shell (opcion 8)
    "root<enter><wait3>",
    "opnsense<enter><wait10>",
    "8<enter><wait3>",
    # IP del Default Switch y config.xml desde el servidor web de Packer
    "dhclient hn0<enter><wait15>",
    "fetch -o /conf/config.xml http://{{ .HTTPIP }}:{{ .HTTPPort }}/config.xml<enter><wait5>",
    # Instalador (copia el sistema en vivo, /conf incluido, al disco)
    # Sin flechas: la letra inicial salta a la opcion (atajos de bsddialog)
    "opnsense-installer<enter><wait10>",
    "<enter><wait5>",   # Keymap: Continue with default keymap
    "I<enter><wait5>",  # Del 1er "Install" (ZFS) salta al siguiente: Install (UFS)
    "d<enter><wait5>",  # Disco: salta de cd0 a da0
    "y<wait5m>",        # Last Chance: boton YES (la tecla lo pulsa, sin Enter)
    "C<enter><wait10>", # Final Configuration: Complete Install
    "<enter>"           # Reboot now
  ]

  communicator     = "ssh"
  ssh_username     = "root"
  ssh_password     = "Prueba2026"
  ssh_timeout      = "30m"
  shutdown_command = "shutdown -p now"
  output_directory = "output-opnsense-267"
}

build {
  sources = ["source.hyperv-iso.opnsense"]

  # Actualizar a la ultima 26.7.x con el metodo oficial (el de la web):
  # configctl la lanza en segundo plano y reinicia sola al terminar.
  # Durante la actualizacion la sesion SSH puede cortarse, asi que se
  # espera en dos pasos: hasta que el actualizador quede libre ("ready").
  provisioner "shell" {
    # El shell de root en OPNsense es csh: "VAR=valor comando" no vale, hay que usar env
    execute_command   = "chmod +x {{ .Path }}; env {{ .Vars }} {{ .Path }}"
    expect_disconnect = true
    # Primer arranque: rc.newwanip reinicia sshd al recibir la IP por DHCP
    # (corta la sesion). Se espera a que el arranque termine.
    pause_before      = "2m"
    inline = [
      "opnsense-version",
      "configctl firmware update",
      "sleep 30",
      "until [ \"$(configctl firmware running)\" = ready ]; do sleep 15; done",
      "sleep 120"
    ]
  }

  # Si el paso anterior se corto, aqui se sigue esperando hasta el reinicio
  provisioner "shell" {
    execute_command   = "chmod +x {{ .Path }}; env {{ .Vars }} {{ .Path }}"
    expect_disconnect = true
    pause_before      = "30s"
    inline = [
      "until [ \"$(configctl firmware running)\" = ready ]; do sleep 15; done",
      "sleep 120"
    ]
  }

  # Comprobacion: si sigue en la 26.7 base, el build falla
  provisioner "shell" {
    execute_command   = "chmod +x {{ .Path }}; env {{ .Vars }} {{ .Path }}"
    # Tras el reinicio de la actualizacion, mismo margen que en el primer arranque
    pause_before      = "4m"
    inline = [
      "opnsense-version",
      "pkg -v",
      "test \"$(opnsense-version -v)\" != 26.7"
    ]
  }

  # Limpieza: cada FW01 debe generar su certificado y sus claves SSH
  provisioner "file" {
    source      = "http/config.xml"
    destination = "/conf/config.xml"
  }

  provisioner "shell" {
    # El shell de root en OPNsense es csh: "VAR=valor comando" no vale, hay que usar env
    execute_command = "chmod +x {{ .Path }}; env {{ .Vars }} {{ .Path }}"
    inline = [
      "rm -f /conf/sshd/ssh_host_*",
      "rm -f /conf/backup/*"
    ]
  }
}
