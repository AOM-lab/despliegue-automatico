Vagrant.configure("2") do |config|
  config.vm.synced_folder ".", "/vagrant", disabled: true

  # ANS01: Ansible (Ubuntu 24.04), red LAB-Gestion. Fase 1
  config.vm.define "ANS01" do |ans|
    ans.vm.box      = "aom/ubuntu-2404"
    ans.vm.hostname = "ANS01"
    ans.vm.network "public_network", bridge: "Default Switch"
    ans.vm.provider "hyperv" do |h|
      h.vmname       = "ANS01"
      h.memory       = 1024
      h.cpus         = 1
      h.linked_clone = true
    end
    ans.vm.provision "paquetes", type: "shell", inline: <<-SHELL
      apt-get update
      DEBIAN_FRONTEND=noninteractive apt-get install -y pipx sshpass
    SHELL
    ans.vm.provision "shell", privileged: false, inline: <<-SHELL
      pipx install --include-deps ansible
      pipx inject ansible pywinrm
      pipx ensurepath
    SHELL
    ans.vm.provision "limpiar-ansible", type: "shell", privileged: false,
      inline: "rm -rf /home/vagrant/ansible"
    ans.vm.provision "copiar-ansible", type: "file",
      source: "ansible", destination: "/home/vagrant/ansible"
    # Al entrar por SSH se empieza en la carpeta de Ansible (ahi esta el inventario)
    ans.vm.provision "carpeta-inicio", type: "shell", privileged: false,
      inline: "grep -qx 'cd ~/ansible' ~/.bashrc || echo 'cd ~/ansible' >> ~/.bashrc"
    ans.trigger.after :up do |t|
      t.info = "Conectando ANS01 a LAB-Gestion"
      t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-nic.ps1 -VMName ANS01 -SwitchName LAB-Gestion" }
    end
  end

  # MON01: Wazuh (Ubuntu 24.04), red LAB-Gestion. Fase 1. 8 GB y 4 CPU: requisitos de
  # Wazuh para un servidor todo en uno con hasta 25 agentes
  config.vm.define "MON01" do |mon|
    mon.vm.box      = "aom/ubuntu-2404"
    mon.vm.hostname = "MON01"
    mon.vm.network "public_network", bridge: "Default Switch"
    mon.vm.provider "hyperv" do |h|
      h.vmname       = "MON01"
      h.memory       = 8192
      h.cpus         = 4
      h.linked_clone = true
    end
    # Segundo disco: la base de datos de vulnerabilidades de Wazuh ocupa unos
    # 13 GB y Wazuh recomienda 50 GB para los datos
    mon.trigger.after :up do |t|
      t.info = "Anadiendo a MON01 el disco de datos"
      t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-disco.ps1 -VMName MON01 -GB 40" }
    end
    mon.trigger.after :up do |t|
      t.info = "Conectando MON01 a LAB-Gestion"
      t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-nic.ps1 -VMName MON01 -SwitchName LAB-Gestion -Mac 00155D0A1E14" }  # 10.10.30.20
    end
    mon.trigger.after :up do |t|
      t.info = "Quitando a MON01 la hora de Hyper-V"
      t.run  = { inline: "powershell -NoProfile -File hyperv/hora-sin-hyperv.ps1 -VMName MON01" }
    end
  end

  # DB01: PostgreSQL (Ubuntu 24.04), red LAB-Servidores. Fase 2
  config.vm.define "DB01" do |db|
    db.vm.box      = "aom/ubuntu-2404"
    db.vm.hostname = "DB01"
    db.vm.network "public_network", bridge: "Default Switch"
    db.vm.provider "hyperv" do |h|
      h.vmname       = "DB01"
      h.memory       = 4096
      h.cpus         = 2
      h.linked_clone = true
    end
    db.trigger.after :up do |t|
      t.info = "Conectando DB01 a LAB-Servidores"
      t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-nic.ps1 -VMName DB01 -SwitchName LAB-Servidores -Mac 00155D0A0A1E" }  # 10.10.10.30
    end
    db.trigger.after :up do |t|
      t.info = "Quitando a DB01 la hora de Hyper-V"
      t.run  = { inline: "powershell -NoProfile -File hyperv/hora-sin-hyperv.ps1 -VMName DB01" }
    end
  end

  # APP01: plataforma de trazabilidad (Ubuntu 24.04), red LAB-Servidores. Fase 2
  config.vm.define "APP01" do |app|
    app.vm.box      = "aom/ubuntu-2404"
    app.vm.hostname = "APP01"
    app.vm.network "public_network", bridge: "Default Switch"
    app.vm.provider "hyperv" do |h|
      h.vmname       = "APP01"
      h.memory       = 2048
      h.cpus         = 2
      h.linked_clone = true
    end
    app.trigger.after :up do |t|
      t.info = "Conectando APP01 a LAB-Servidores"
      t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-nic.ps1 -VMName APP01 -SwitchName LAB-Servidores -Mac 00155D0A0A28" }  # 10.10.10.40
    end
    app.trigger.after :up do |t|
      t.info = "Quitando a APP01 la hora de Hyper-V"
      t.run  = { inline: "powershell -NoProfile -File hyperv/hora-sin-hyperv.ps1 -VMName APP01" }
    end
  end

  # WEB01: portal de clientes en la DMZ (Ubuntu 24.04). Complemento de la fase 3, opcional: no
  # arranca con un "vagrant up" sin nombre
  config.vm.define "WEB01", autostart: false do |web|
    web.vm.box      = "aom/ubuntu-2404"
    web.vm.hostname = "WEB01"
    web.vm.network "public_network", bridge: "Default Switch"
    web.vm.provider "hyperv" do |h|
      h.vmname       = "WEB01"
      h.memory       = 2048
      h.cpus         = 2
      h.linked_clone = true
    end
    web.trigger.after :up do |t|
      t.info = "Conectando WEB01 a LAB-DMZ"
      t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-nic.ps1 -VMName WEB01 -SwitchName LAB-DMZ -Mac 00155D0A320A" }  # 10.10.50.10
    end
    web.trigger.after :up do |t|
      t.info = "Quitando a WEB01 la hora de Hyper-V"
      t.run  = { inline: "powershell -NoProfile -File hyperv/hora-sin-hyperv.ps1 -VMName WEB01" }
    end
  end

  # KALI: el atacante en la red Externa (203.0.113.0/24, hace de internet).
  # Complemento de la fase 3, opcional. Box oficial de Kali (kalilinux/rolling), con proveedor
  # Hyper-V desde Vagrant 2.4.8. No la gestiona Ansible: se configura con estos
  # provisionadores, que solo se lanzan a mano (run: "never")
  config.vm.define "KALI", autostart: false do |k|
    k.vm.box      = "kalilinux/rolling"
    k.vm.hostname = "KALI"
    k.vm.network "public_network", bridge: "Default Switch"
    k.vm.provider "hyperv" do |h|
      h.vmname       = "KALI"
      h.memory       = 3072
      h.cpus         = 2
      h.linked_clone = true
    end
    k.vm.provision "red-externa", type: "shell", run: "never", path: "kali/red-externa.sh",
      args: ["00:15:5d:cb:71:42", "203.0.113.66", "203.0.113.1", "portal.aomtech.lab"]
    # Puertos que deben verse abiertos en FW01 desde fuera (los publicados)
    k.vm.provision "comprobar", type: "shell", run: "never", path: "kali/comprobar.sh",
      args: ["203.0.113.1", "portal.aomtech.lab", "443"]
    k.trigger.after :up do |t|
      t.info = "Conectando KALI a LAB-Externa"
      t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-nic.ps1 -VMName KALI -SwitchName LAB-Externa -Mac 00155DCB7142" }  # 203.0.113.66
    end
  end

  # Maquinas Windows. MAC de la tarjeta LAB: 00-15-5D-0A-<red>-<host> en
  # hexadecimal (0A = 10, 14 = 20, 1E = 30). PC01 recibe la IP por DHCP.
  {
    # Fase 1
    "DC01"  => { box: "aom/windows-server-2022", memoria: 4096, red: "LAB-Servidores",   mac: "00155D0A0A0A" },  # 10.10.10.10
    "DC02"  => { box: "aom/windows-server-2022", memoria: 3072, red: "LAB-Servidores",   mac: "00155D0A0A0B" },  # 10.10.10.11
    "ADM01" => { box: "aom/windows-11-adm",      memoria: 4096, red: "LAB-Gestion",      mac: "00155D0A1E0A" },  # 10.10.30.10
    "PC01"  => { box: "aom/windows-11",          memoria: 4096, red: "LAB-Trabajadores", mac: "00155D0A1401" },  # DHCP
    # Fase 2
    "CA01"  => { box: "aom/windows-server-2022", memoria: 2048, red: "LAB-Servidores",   mac: "00155D0A0A0F" },  # 10.10.10.15
    "FS01"  => { box: "aom/windows-server-2022", memoria: 3072, red: "LAB-Servidores",   mac: "00155D0A0A14", disco: 20 },  # 10.10.10.20
    # BKP01: servidor de copias (fuera del dominio). Disco de datos dinamico
    # para la zona de entrada y el almacen (con deduplicacion)
    "BKP01" => { box: "aom/windows-server-2022", memoria: 4096, red: "LAB-Copias", mac: "00155D0A280A", disco: 300 },  # 10.10.40.10
    # Complementos de la fase 3 (opcionales): mas puestos de trabajo, por DHCP
    "PC02"  => { box: "aom/windows-11",          memoria: 4096, red: "LAB-Trabajadores", mac: "00155D0A1402" },  # DHCP
    "PC03"  => { box: "aom/windows-11",          memoria: 4096, red: "LAB-Trabajadores", mac: "00155D0A1403" },  # DHCP
  }.each do |nombre, d|
    config.vm.define nombre, autostart: !nombre.start_with?("PC") do |w|
      w.vm.box          = d[:box]
      w.vm.hostname     = nombre
      w.vm.communicator = "winrm"
      w.vm.guest        = :windows
      w.vm.boot_timeout = 900
      w.vm.network "public_network", bridge: "Default Switch"
      w.vm.provider "hyperv" do |h|
        h.vmname       = nombre
        h.memory       = d[:memoria]
        h.cpus         = 2
        h.linked_clone = true
      end
      # Disco de datos (FS01: las carpetas compartidas; BKP01: las copias)
      if d[:disco]
        w.trigger.after :up do |t|
          t.info = "Anadiendo a #{nombre} el disco de datos"
          t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-disco.ps1 -VMName #{nombre} -GB #{d[:disco]}" }
        end
      end
      w.trigger.after :up do |t|
        t.info = "Conectando #{nombre} a #{d[:red]}"
        t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-nic.ps1 -VMName #{nombre} -SwitchName #{d[:red]} -Mac #{d[:mac]}" }
      end
      w.trigger.after :up do |t|
        t.info = "Quitando a #{nombre} la hora de Hyper-V"
        t.run  = { inline: "powershell -NoProfile -File hyperv/hora-sin-hyperv.ps1 -VMName #{nombre}" }
      end
    end
  end
end
