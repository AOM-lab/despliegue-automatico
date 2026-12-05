packer {
  required_plugins {
    hyperv  = { version = ">= 1.1.0", source = "github.com/hashicorp/hyperv" }
    vagrant = { version = ">= 1.1.0", source = "github.com/hashicorp/vagrant" }
  }
}

# Dos plantillas desde la misma ISO:
#   base: Windows 11 limpio (PC01, PC02, PC03)       packer build -only="hyperv-iso.base" .
#   adm:  Windows 11 con las RSAT ya instaladas (ADM01) packer build -only="hyperv-iso.adm" .
# Las RSAT tardan unos 35 minutos en descargarse de Windows Update: en la
# plantilla se pagan una vez y no en cada despliegue.
source "hyperv-iso" "win11" {
  iso_url      = "../../Isos/Windows11_Enterprise_26H2_EVAL_en-us.iso"
  iso_checksum = "sha256:bc3f24086ebadc94489066b5ad78089e2cf5c3491e90e790bb81a2b199c10e38"

  generation           = 2
  enable_secure_boot   = true
  secure_boot_template = "MicrosoftWindows"
  # Disco primero: vacio arranca la ISO; instalado arranca Windows
  first_boot_device = "SCSI:0:0"
  boot_order        = ["SCSI:0:0", "SCSI:0:1"]
  switch_name       = "Default Switch"

  cpus      = 2
  memory    = 4096
  # 64 GB: minimo de almacenamiento de Windows 11 (disco dinamico, ocupa lo usado)
  disk_size = 65536

  # Gen2 no tiene disquetera: el archivo de respuestas va en un CD (oscdimg)
  cd_files = ["answer/autounattend.xml"]

  # "Press any key to boot from CD or DVD": se pulsa espacio varias veces
  boot_wait    = "1s"
  boot_command = ["<spacebar><wait><spacebar><wait><spacebar><wait><spacebar><wait><spacebar>"]

  communicator   = "winrm"
  winrm_username = "vagrant"
  winrm_password = "vagrant"
  winrm_timeout  = "1h"

  # Tras el sysprep, WinRM ya no acepta ordenes nuevas: el propio script
  # de sysprep apaga la VM y Packer solo espera
  disable_shutdown = true
  shutdown_timeout = "15m"
}

build {
  source "source.hyperv-iso.win11" {
    name             = "base"
    vm_name          = "packer-win11"
    output_directory = "output-win11"
  }
  source "source.hyperv-iso.win11" {
    name             = "adm"
    vm_name          = "packer-win11-adm"
    output_directory = "output-win11-adm"
  }

  provisioner "powershell" {
    inline = [
      "(Get-CimInstance Win32_OperatingSystem).Caption",
      "(Get-CimInstance Win32_OperatingSystem).Version"
    ]
  }

  # Solo ADM01: que Windows Update no instale actualizaciones por su cuenta
  # mientras se descargan las RSAT. Con la ISO de septiembre, en diciembre de
  # 2026 se ponia a actualizar a la vez y la de DHCP fallaba siempre
  # ("The system cannot find the file specified"). Se reinicia para que la
  # directiva se aplique antes de empezar.
  provisioner "powershell" {
    only = ["hyperv-iso.adm"]
    inline = [
      "New-Item -Path 'HKLM:\\SOFTWARE\\Policies\\Microsoft\\Windows\\WindowsUpdate\\AU' -Force | Out-Null",
      "Set-ItemProperty -Path 'HKLM:\\SOFTWARE\\Policies\\Microsoft\\Windows\\WindowsUpdate\\AU' -Name NoAutoUpdate -Value 1 -Type DWord"
    ]
  }
  provisioner "windows-restart" {
    only            = ["hyperv-iso.adm"]
    restart_timeout = "30m"
  }

  # Solo ADM01: RSAT. Como SYSTEM, porque Windows Update no funciona con el
  # inicio de sesion de red de WinRM (lo mismo que en adm01.yml)
  provisioner "powershell" {
    only              = ["hyperv-iso.adm"]
    elevated_user     = "SYSTEM"
    elevated_password = ""
    script            = "scripts/rsat.ps1"
  }

  # Solo ADM01: se quita la directiva, ADM01 se actualiza con normalidad en el lab
  provisioner "powershell" {
    only   = ["hyperv-iso.adm"]
    inline = ["Remove-Item -Path 'HKLM:\\SOFTWARE\\Policies\\Microsoft\\Windows\\WindowsUpdate' -Recurse -Force"]
  }

  # Respuestas para el primer arranque de cada copia tras sysprep
  provisioner "file" {
    source      = "answer/unattend-sysprep.xml"
    destination = "C:\\Windows\\Temp\\unattend.xml"
  }

  # Sysprep: cada copia tendra su propio SID (necesario para unirla al dominio)
  provisioner "powershell" {
    script = "scripts/sysprep.ps1"
  }

  post-processor "vagrant" {
    output = "../../boxes/windows-11${source.name == "adm" ? "-adm" : ""}-hyperv.box"
  }
}
