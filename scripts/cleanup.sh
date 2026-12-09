#!/usr/bin/env bash
# Supprime l'application. Les volumes sont en Retain : les données restent sur le serveur NFS
# et les PersistentVolume passent à l'état Released (à supprimer à la main si voulu).
set -euo pipefail
cd "$(dirname "$0")/../k8s"
VARIANT="${1:-dynamic-nfs}"
kubectl delete -k "overlays/${VARIANT}" --ignore-not-found
kubectl get pv
