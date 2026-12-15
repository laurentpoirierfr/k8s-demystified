#!/usr/bin/env bash
# Annexe A.1 : les objets définis dans cette page du glossaire, tels que
# le labo complet les connaît (nom court, API, rangés ou non dans un espace
# de noms). Ne fait que lire.
#   make labo-complet && ./demo.sh
set -euo pipefail
cd "$(dirname "$0")"
export KUBECONFIG=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}

printf '== 1. Les objets de cette page\n'
../objets.sh Namespace Node Pod ReplicaSet Deployment DaemonSet Job CronJob \
	Service EndpointSlice Event Lease CustomResourceDefinition

printf '\n== 2. Ce que le labo connaît\n'
types=$(kubectl api-resources --no-headers | wc -l)
crd=$(kubectl get crd --no-headers | wc -l)
echo "  types d'objets : $types, dont $crd ajoutés par des CRD"
echo "  groupes d'API : $(kubectl api-versions | cut -d/ -f1 | sort -u | wc -l)"
