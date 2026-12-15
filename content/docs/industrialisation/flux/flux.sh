#!/usr/bin/env bash
# Installe ou met à jour Flux dans le labo complet (chapitre V.7), par son
# manifeste d'installation, vérifié par son empreinte. Pas de CLI flux : tout
# passe par kubectl. Rejouable ; appelé par les démonstrations.
#   ./flux.sh            installe ou met à jour
#   ./flux.sh supprime   désinstalle Flux (contrôleurs, CRD, espace de noms)
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)
# shellcheck source=/dev/null
. "$racine/versions.env"
export KUBECONFIG=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

curl -fsSL -o "$tmp/install.yaml" \
	"https://github.com/fluxcd/flux2/releases/download/$FLUX_VERSION/install.yaml"
echo "$FLUX_INSTALL_SHA256  $tmp/install.yaml" | sha256sum -c --quiet

if [ "${1:-}" = supprime ]; then
	kubectl delete -f "$tmp/install.yaml" --ignore-not-found --wait=true >/dev/null
	exit 0
fi
kubectl apply --server-side --force-conflicts -f "$tmp/install.yaml" >/dev/null
kubectl -n flux-system rollout status deployment --timeout=300s >/dev/null
echo "Flux $FLUX_VERSION : $(kubectl -n flux-system get deployments --no-headers | wc -l) contrôleurs prêts"
