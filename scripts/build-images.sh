#!/usr/bin/env bash
# Construit les trois images avec Docker puis les importe dans containerd (espace de
# noms k8s.io), celui que lit kubelet. Sans cet import, une image construite par Docker
# reste invisible pour Kubernetes sur un nœud qui utilise containerd.
# À lancer sur chaque nœud, ou remplacer par un push vers un registre.
set -euo pipefail
cd "$(dirname "$0")/../docker"

TAG="${TAG:-1.0}"
IMPORT="${IMPORT:-yes}"

for img in mariadb php-fpm apache; do
    case "$img" in
        mariadb) name=wp-mariadb ;;
        php-fpm) name=wp-phpfpm ;;
        apache)  name=wp-apache ;;
    esac
    echo "[build] ${name}:${TAG}"
    docker build -t "${name}:${TAG}" "${img}"
    if [[ "${IMPORT}" == "yes" ]]; then
        docker save "${name}:${TAG}" | sudo ctr -n k8s.io images import -
    fi
done

[[ "${IMPORT}" == "yes" ]] && sudo ctr -n k8s.io images ls -q | grep -E 'wp-(mariadb|phpfpm|apache)'
