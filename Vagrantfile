Vagrant.configure("2") do |config|

  config.vm.box = "bento/ubuntu-24.04"

  nodes = [
    {
      name: "k8s-master",
      ip: "192.168.81.101",
      memory: 4096,
      cpus: 2,
      role: "master"
    },
    {
      name: "k8s-worker1",
      ip: "192.168.81.102",
      memory: 4096,
      cpus: 2,
      role: "worker"
    },
    {
      name: "k8s-worker2",
      ip: "192.168.81.103",
      memory: 4096,
      cpus: 2,
      role: "worker"
    },
    {
      name: "dev-server",
      ip: "192.168.81.104",
      memory: 2048,
      cpus: 1
    },
    {
      name: "deploy-server",
      ip: "192.168.81.105",
      memory: 2048,
      cpus: 1
    },
    {
      name: "ha-proxy",
      ip: "192.168.81.100",
      memory: 1024,
      cpus: 1
    }
  ]

  # Provision K8s nodes (master first, then workers)
  nodes.each do |node|
    next unless node[:role] # Skip non-K8s nodes (dev-server, deploy-server)

    config.vm.define node[:name] do |n|
      n.vm.hostname = node[:name]
      n.vm.network "private_network", ip: node[:ip]

      n.vm.provider "vmware_desktop" do |vmw|
        vmw.vmx["displayName"] = node[:name]
        vmw.vmx["memsize"]     = node[:memory].to_s
        vmw.vmx["numvcpus"]    = node[:cpus].to_s
        vmw.vmx["ethernet0.pcislotnumber"] = "160"
        vmw.vmx["ethernet1.pcislotnumber"] = "224"
      end

      # Common provisioning for all K8s nodes
      n.vm.provision "shell", path: "scripts/common.sh"

      # Role-specific provisioning
      if node[:role] == "master"
        n.vm.provision "shell", path: "scripts/master.sh"
      elsif node[:role] == "worker"
        n.vm.provision "shell", path: "scripts/worker.sh"
      end
    end
  end

  # Non-K8s VMs (dev-server, deploy-server)
  nodes.each do |node|
    next if node[:role] # Skip K8s nodes, already defined above

    config.vm.define node[:name] do |n|
      n.vm.hostname = node[:name]
      n.vm.network "private_network", ip: node[:ip]

      n.vm.provider "vmware_desktop" do |vmw|
        vmw.vmx["displayName"] = node[:name]
        vmw.vmx["memsize"]     = node[:memory].to_s
        vmw.vmx["numvcpus"]    = node[:cpus].to_s
        vmw.vmx["ethernet0.pcislotnumber"] = "160"
        vmw.vmx["ethernet1.pcislotnumber"] = "224"
      end
    end
  end
end