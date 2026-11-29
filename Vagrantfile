Vagrant.configure("2") do |config|
  config.vm.synced_folder ".", "/vagrant", disabled: true

  # ANS01: Ansible (Ubuntu 24.04), red LAB-Gestion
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

  # Controladores de dominio (Windows Server 2022), red LAB-Servidores.
  # MAC de la tarjeta LAB: 00-15-5D-0A-<red>-<host> en hexadecimal (0A = 10)
  {
    "DC01" => { memoria: 4096, mac: "00155D0A0A0A" },  # 10.10.10.10
    "DC02" => { memoria: 3072, mac: "00155D0A0A0B" },  # 10.10.10.11
  }.each do |nombre, d|
    config.vm.define nombre do |dc|
      dc.vm.box          = "aom/windows-server-2022"
      dc.vm.hostname     = nombre
      dc.vm.communicator = "winrm"
      dc.vm.guest        = :windows
      dc.vm.boot_timeout = 900
      dc.vm.network "public_network", bridge: "Default Switch"
      dc.vm.provider "hyperv" do |h|
        h.vmname       = nombre
        h.memory       = d[:memoria]
        h.cpus         = 2
        h.linked_clone = true
      end
      dc.trigger.after :up do |t|
        t.info = "Conectando #{nombre} a LAB-Servidores"
        t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-nic.ps1 -VMName #{nombre} -SwitchName LAB-Servidores -Mac #{d[:mac]}" }
      end
      dc.trigger.after :up do |t|
        t.info = "Quitando a #{nombre} la hora de Hyper-V"
        t.run  = { inline: "powershell -NoProfile -File hyperv/hora-sin-hyperv.ps1 -VMName #{nombre}" }
      end
    end
  end
end
