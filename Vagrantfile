Vagrant.configure("2") do |config|
  config.vm.box = "aom/ubuntu-2404"
  config.vm.synced_folder ".", "/vagrant", disabled: true

  config.vm.define "ANS01" do |ans|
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

    ans.trigger.after :up do |t|
      t.info = "Conectando ANS01 a LAB-Gestion"
      t.run  = { inline: "powershell -NoProfile -File hyperv/agregar-nic.ps1 -VMName ANS01 -SwitchName LAB-Gestion" }
    end
  end
end