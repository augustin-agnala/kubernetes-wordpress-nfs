#!/usr/bin/env bash
# Initialise le plan de contrôle (kubeadm) et le réseau de pods Flannel.
# Écrit la commande de jonction dans JOIN_FILE pour les workers.
#   sudo NODE_IP=10.20.0.10 ./k8s-control-plane.sh
set -euo pipefail

NODE_IP="${NODE_IP:?adresse du plan de contrôle}"
POD_CIDR="${POD_CIDR:-10.244.0.0/16}"
FLANNEL_VERSION="${FLANNEL_VERSION:-v0.25.6}"
JOIN_FILE="${JOIN_FILE:-/vagrant/.kube-join.sh}"
ADMIN_USER="${ADMIN_USER:-vagrant}"

log() { printf '[control-plane] %s\n' "$*"; }
[[ $EUID -eq 0 ]] || { echo "à lancer en root" >&2; exit 1; }

if [[ ! -f /etc/kubernetes/admin.conf ]]; then
    log "kubeadm init"
    kubeadm init --apiserver-advertise-address="${NODE_IP}" --pod-network-cidr="${POD_CIDR}"
fi

log "kubeconfig pour ${ADMIN_USER}"
home=$(getent passwd "${ADMIN_USER}" | cut -d: -f6)
install -d -o "${ADMIN_USER}" -g "${ADMIN_USER}" "${home}/.kube"
install -m 0600 -o "${ADMIN_USER}" -g "${ADMIN_USER}" /etc/kubernetes/admin.conf "${home}/.kube/config"
export KUBECONFIG=/etc/kubernetes/admin.conf

log "Flannel ${FLANNEL_VERSION} (le réseau de pods par défaut de Flannel est ${POD_CIDR})"
kubectl apply -f "https://github.com/flannel-io/flannel/releases/download/${FLANNEL_VERSION}/kube-flannel.yml"
# Avec Vagrant, Flannel doit utiliser l'interface du réseau privé (eth1), pas le NAT
kubectl -n kube-flannel patch daemonset kube-flannel-ds --type=json \
    -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--iface=eth1"}]' || true

log "commande de jonction : ${JOIN_FILE} (contient un jeton, ignorée par git)"
umask 077
kubeadm token create --print-join-command > "${JOIN_FILE}"
