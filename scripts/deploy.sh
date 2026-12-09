#!/usr/bin/env bash
# Déploie WordPress avec la variante de stockage choisie et attend que tout soit prêt.
#   ./deploy.sh dynamic-nfs   (par défaut)   |   ./deploy.sh static-nfs
set -euo pipefail
cd "$(dirname "$0")/../k8s"

VARIANT="${1:-dynamic-nfs}"
[[ -d "overlays/${VARIANT}" ]] || { echo "variante inconnue : ${VARIANT}" >&2; exit 1; }
[[ -f base/secrets.env ]] || { echo "créer k8s/base/secrets.env à partir de secrets.env.example" >&2; exit 1; }

kubectl apply -k "overlays/${VARIANT}"

kubectl -n wordpress rollout status statefulset/mariadb --timeout=300s
kubectl -n wordpress rollout status deployment/phpfpm --timeout=600s
kubectl -n wordpress rollout status deployment/web --timeout=180s

kubectl -n wordpress get pods,pvc -o wide
echo "WordPress : http://<adresse d'un nœud>:30080"
