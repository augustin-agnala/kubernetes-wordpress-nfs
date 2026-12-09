#!/usr/bin/env bash
# Joint le nœud au cluster avec la commande écrite par k8s-control-plane.sh.
set -euo pipefail

JOIN_FILE="${JOIN_FILE:-/vagrant/.kube-join.sh}"
[[ $EUID -eq 0 ]] || { echo "à lancer en root" >&2; exit 1; }

if [[ -f /etc/kubernetes/kubelet.conf ]]; then
    echo "[worker] déjà membre du cluster"
    exit 0
fi
[[ -s "${JOIN_FILE}" ]] || { echo "[worker] ${JOIN_FILE} absent : provisionner d'abord le plan de contrôle" >&2; exit 1; }
bash "${JOIN_FILE}"
