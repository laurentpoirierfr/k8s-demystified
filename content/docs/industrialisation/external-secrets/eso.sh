#!/usr/bin/env bash
# Installe ou met à jour External Secrets Operator dans le labo complet
# (chapitre V.5), par sa charte Helm. Rejouable ; appelé par les démonstrations.
#   ./eso.sh            installe ou met à jour
#   ./eso.sh supprime   désinstalle ESO (et ses ressources personnalisées)
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)
# shellcheck source=/dev/null
. "$racine/versions.env"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO

if [ "${1:-}" = supprime ]; then
	helm uninstall external-secrets -n external-secrets --wait
	kubectl delete namespace external-secrets --ignore-not-found
	exit 0
fi

helm upgrade --install external-secrets oci://ghcr.io/external-secrets/charts/external-secrets \
	--version "$ESO_CHART_VERSION" --namespace external-secrets --create-namespace \
	--values eso-valeurs.yaml --wait --timeout 5m >/dev/null
echo "External Secrets Operator $(kubectl -n external-secrets get deploy external-secrets \
	-o jsonpath='{.spec.template.spec.containers[0].image}' | sed 's/.*://')"
