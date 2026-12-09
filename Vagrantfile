# -*- mode: ruby -*-
# Labo complet : 1 plan de contrôle, 2 workers, 1 serveur NFS (Debian 12, VirtualBox).
#   vagrant up nfs cp1 && vagrant up worker1 worker2
# Adresses fictives sur un réseau privé hôte (à autoriser dans /etc/vbox/networks.conf).
# Environ 11 Go de RAM pour l'ensemble.

NET = "10.20.0"
NODES = {
  "nfs"     => { ip: "#{NET}.40", cpus: 1, memory: 1024 },
  "cp1"     => { ip: "#{NET}.10", cpus: 2, memory: 4096 },
  "worker1" => { ip: "#{NET}.11", cpus: 2, memory: 3072 },
  "worker2" => { ip: "#{NET}.12", cpus: 2, memory: 3072 },
}.freeze

Vagrant.configure("2") do |config|
  config.vm.box = "debian/bookworm64"
  config.vm.synced_folder ".", "/vagrant", type: "rsync",
    rsync__exclude: [".git/", "docs/"]

  NODES.each do |name, spec|
    config.vm.define name do |node|
      node.vm.hostname = name
      node.vm.network "private_network", ip: spec[:ip]

      node.vm.provider "virtualbox" do |vb|
        vb.name = "k8s-#{name}"
        vb.cpus = spec[:cpus]
        vb.memory = spec[:memory]
      end

      case name
      when "nfs"
        node.vm.provision "shell", path: "scripts/setup-nfs-server.sh",
          env: { "ALLOWED_CIDR" => "#{NET}.0/24" }
      when "cp1"
        node.vm.provision "shell", path: "scripts/k8s-node-common.sh", env: { "NODE_IP" => spec[:ip] }
        node.vm.provision "shell", path: "scripts/k8s-control-plane.sh", env: { "NODE_IP" => spec[:ip] }
        # La commande de jonction est recopiée vers l'hôte pour les workers (fichier ignoré par git)
        node.trigger.after :provision, :up do |t|
          t.run = { inline: "vagrant ssh cp1 -c 'sudo cat /vagrant/.kube-join.sh' -- -q > .kube-join.sh" }
        end
      else
        node.vm.provision "shell", path: "scripts/k8s-node-common.sh", env: { "NODE_IP" => spec[:ip] }
        node.vm.provision "file", source: ".kube-join.sh", destination: "/tmp/kube-join.sh"
        node.vm.provision "shell", path: "scripts/k8s-worker.sh", env: { "JOIN_FILE" => "/tmp/kube-join.sh" }
      end
    end
  end
end
