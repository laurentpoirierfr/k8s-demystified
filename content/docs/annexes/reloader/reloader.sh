#!/usr/bin/env bash
# Installe ou met à jour Reloader dans le labo complet (annexe G), par sa
# charte Helm. Rejouable ; appelé par les démonstrations.
#   ./reloader.sh            installe ou met à jour
#   ./reloader.sh supprime   désinstalle Reloader
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)
# shellcheck source=/dev/null
. "$racine/versions.env"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO

if [ "${1:-}" = supprime ]; then
	helm uninstall reloader -n reloader --wait
	kubectl delete namespace reloader --ignore-not-found
	exit 0
fi

helm repo add stakater https://stakater.github.io/stakater-charts >/dev/null 2>&1 || true
helm repo update stakater >/dev/null
helm upgrade --install reloader stakater/reloader --version "$RELOADER_CHART_VERSION" \
	--namespace reloader --create-namespace --values reloader-valeurs.yaml \
	--wait --timeout 5m >/dev/null
echo "Reloader $(kubectl -n reloader get deploy reloader-reloader \
	-o jsonpath='{.spec.template.spec.containers[0].image}' | sed 's/.*://')"
