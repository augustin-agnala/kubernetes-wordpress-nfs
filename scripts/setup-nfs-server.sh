#!/usr/bin/env bash
# Serveur NFS du cluster (Debian 12) : exports pour les volumes statiques et dynamiques.
#   sudo ALLOWED_CIDR=10.20.0.0/24 ./setup-nfs-server.sh
set -euo pipefail

EXPORT_ROOT="${EXPORT_ROOT:-/srv/nfs/k8s}"
ALLOWED_CIDR="${ALLOWED_CIDR:-10.20.0.0/24}"

log() { printf '[nfs] %s\n' "$*"; }
[[ $EUID -eq 0 ]] || { echo "à lancer en root" >&2; exit 1; }

log "paquets"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq nfs-kernel-server >/dev/null

log "répertoires sous ${EXPORT_ROOT}"
# mariadb et wordpress : volumes statiques ; dynamic : racine du provisionneur nfs-subdir
install -d -m 0755 "${EXPORT_ROOT}"
for d in mariadb wordpress dynamic; do
    install -d -m 0755 "${EXPORT_ROOT}/${d}"
done

log "exports limités à ${ALLOWED_CIDR}"
# no_root_squash : les entrypoints démarrent en root pour initialiser les volumes
# (chown du répertoire de données MariaDB). Compromis de labo, limité au réseau du cluster.
cat > /etc/exports.d/k8s.exports <<EXPORTS
${EXPORT_ROOT}/mariadb   ${ALLOWED_CIDR}(rw,sync,no_subtree_check,no_root_squash)
${EXPORT_ROOT}/wordpress ${ALLOWED_CIDR}(rw,sync,no_subtree_check,no_root_squash)
${EXPORT_ROOT}/dynamic   ${ALLOWED_CIDR}(rw,sync,no_subtree_check,no_root_squash)
EXPORTS

# NFSv4 seulement : un seul port (2049/tcp) à ouvrir, pas de rpcbind côté clients
sed -i 's/^#\?\s*RPCNFSDOPTS=.*/RPCNFSDOPTS="-N 2 -N 3"/' /etc/default/nfs-kernel-server
sed -i 's/^#\?\s*RPCMOUNTDOPTS=.*/RPCMOUNTDOPTS="--manage-gids -N 2 -N 3"/' /etc/default/nfs-kernel-server

systemctl enable --now nfs-kernel-server
systemctl restart nfs-kernel-server
exportfs -ra

if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then
    ufw allow from "${ALLOWED_CIDR}" to any port 2049 proto tcp
fi

log "exports actifs :"
exportfs -v
