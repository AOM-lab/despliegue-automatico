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
  end
end