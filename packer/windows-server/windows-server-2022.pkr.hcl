packer {
  required_plugins {
    hyperv  = { version = ">= 1.1.0", source = "github.com/hashicorp/hyperv" }
    vagrant = { version = ">= 1.1.0", source = "github.com/hashicorp/vagrant" }
  }
}

source "hyperv-iso" "ws2022" {
  vm_name      = "packer-ws2022"
  iso_url      = "../../Isos/WindowsServer2022_EVAL_en-us.iso"
  iso_checksum = "sha256:3e4fa6d8507b554856fc9ca6079cc402df11a8b79344871669f0251535255325"

  generation           = 2
  enable_secure_boot   = true
  secure_boot_template = "MicrosoftWindows"
  # Disco primero: vacio arranca la ISO; instalado arranca Windows
  first_boot_device = "SCSI:0:0"
  boot_order        = ["SCSI:0:0", "SCSI:0:1"]
  switch_name       = "Default Switch"

  cpus      = 2
  memory    = 4096
  disk_size = 40960

  # Gen2 no tiene disquetera: el archivo de respuestas va en un CD (oscdimg)
  cd_files = ["answer/autounattend.xml"]

  # "Press any key to boot from CD or DVD": se pulsa espacio varias veces
  boot_wait    = "1s"
  boot_command = ["<spacebar><wait><spacebar><wait><spacebar><wait><spacebar><wait><spacebar>"]

  communicator   = "winrm"
  winrm_username = "vagrant"
  winrm_password = "vagrant"
  winrm_timeout  = "1h"

  # Tras el sysprep, WinRM ya no acepta ordenes nuevas ("received error
  # response"): el propio script de sysprep apaga la VM y Packer solo espera
  disable_shutdown = true
  shutdown_timeout = "15m"
  output_directory = "output-ws2022"
}

build {
  sources = ["source.hyperv-iso.ws2022"]

  provisioner "powershell" {
    inline = [
      "(Get-CimInstance Win32_OperatingSystem).Caption",
      "(Get-CimInstance Win32_OperatingSystem).Version"
    ]
  }

  # Respuestas para el primer arranque de cada copia tras sysprep
  provisioner "file" {
    source      = "answer/unattend-sysprep.xml"
    destination = "C:\\Windows\\Temp\\unattend.xml"
  }

  # Sysprep: cada copia de la plantilla tendra su propio SID (imprescindible para AD)
  provisioner "powershell" {
    script = "scripts/sysprep.ps1"
  }

  post-processor "vagrant" {
    output = "../../boxes/windows-server-2022-hyperv.box"
  }
}
