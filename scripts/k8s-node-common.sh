#!/usr/bin/env bash
# Prérequis communs aux nœuds Kubernetes (Debian 12) : containerd, kubeadm, kubelet, kubectl.
#   sudo NODE_IP=10.20.0.11 ./k8s-node-common.sh
set -euo pipefail

K8S_MINOR="${K8S_MINOR:-v1.30}"
NODE_IP="${NODE_IP:?adresse du nœud sur le réseau du cluster}"

log() { printf '[node] %s\n' "$*"; }
[[ $EUID -eq 0 ]] || { echo "à lancer en root" >&2; exit 1; }
export DEBIAN_FRONTEND=noninteractive

log "swap désactivé (exigé par kubelet)"
swapoff -a
sed -i '/\sswap\s/ s/^\([^#]\)/#\1/' /etc/fstab

log "modules et sysctl réseau"
cat > /etc/modules-load.d/k8s.conf <<MODS
overlay
br_netfilter
MODS
modprobe overlay
modprobe br_netfilter
cat > /etc/sysctl.d/99-k8s.conf <<SYSCTL
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
SYSCTL
sysctl --system >/dev/null

log "containerd (cgroup systemd) et client NFS"
apt-get update -qq
apt-get install -y -qq containerd nfs-common curl gpg apt-transport-https >/dev/null
install -d /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

log "kubeadm, kubelet, kubectl ${K8S_MINOR}"
install -d -m 0755 /etc/apt/keyrings
curl -fsSL "https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/Release.key" \
    | gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/ /" \
    > /etc/apt/sources.list.d/kubernetes.list
apt-get update -qq
apt-get install -y -qq kubelet kubeadm kubectl >/dev/null
apt-mark hold kubelet kubeadm kubectl >/dev/null

# Avec Vagrant, la première interface est le NAT : on force l'adresse du réseau du cluster
echo "KUBELET_EXTRA_ARGS=--node-ip=${NODE_IP}" > /etc/default/kubelet
systemctl enable kubelet
log "nœud prêt"
