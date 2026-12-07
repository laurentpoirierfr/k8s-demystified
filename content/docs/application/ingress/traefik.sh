#!/usr/bin/env bash
# Installe ou met à jour Traefik dans le labo complet (chapitre III.3), avec
# les ressources de la Gateway API. Rejouable ; appelé par les trois pages.
#   ./traefik.sh            installe ou met à jour
#   ./traefik.sh supprime   désinstalle Traefik (pas la Gateway API)
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)
# shellcheck source=/dev/null
. "$racine/versions.env"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO

if [ "${1:-}" = supprime ]; then
	helm uninstall traefik -n traefik --wait
	kubectl delete namespace traefik --ignore-not-found
	exit 0
fi

# les ressources de la Gateway API, canal standard
kubectl apply --server-side -f \
	"https://github.com/kubernetes-sigs/gateway-api/releases/download/$GATEWAY_API_VERSION/standard-install.yaml" \
	>/dev/null
helm upgrade --install traefik oci://ghcr.io/traefik/helm/traefik \
	--version "$TRAEFIK_CHART_VERSION" --namespace traefik --create-namespace \
	--values traefik-valeurs.yaml --wait --timeout 5m >/dev/null
echo "Traefik $(kubectl -n traefik get deploy traefik -o jsonpath='{.spec.template.spec.containers[0].image}' | sed 's/.*://'), adresse $(kubectl -n traefik get svc traefik -o jsonpath='{.status.loadBalancer.ingress[0].ip}')"
