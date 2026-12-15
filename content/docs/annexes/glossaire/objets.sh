#!/usr/bin/env bash
# Annexe A : les objets d'une page du glossaire, tels que le cluster les
# connaît : nom court, groupe et version d'API, objet rangé ou non dans un
# espace de noms. Lit seulement.
#   ./objets.sh Pod Deployment Gateway:gateway.networking.k8s.io …
# Un type présent dans deux groupes (Gateway, NetworkPolicy…) se précise
# par « :groupe ». Labo complet par défaut (KUBECONFIG_LABO).
set -euo pipefail
export KUBECONFIG=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
kubectl api-resources | python3 -I "$(dirname "$0")/objets.py" "$@"
