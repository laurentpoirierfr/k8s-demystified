#!/usr/bin/env bash
# Chapitre III.5.3 : ajouter des copies quand la charge monte, l'HPA.
#   make labo-complet && ./demo.sh
#
# La boutique (100m réservés par copie) et un HorizontalPodAutoscaler qui
# vise 50 % de la request, entre 2 et 10 copies. Puis 3 clients appellent
# GET /calcul sans arrêt pendant 4 minutes, et s'arrêtent : on suit l'HPA
# toutes les 15 s.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin. Durée : environ 10 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
NS=boutique
CLIENTS=3
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
# une ligne : temps, utilisation moyenne vue par l'HPA, copies voulues et prêtes
ligne() {
	local u
	u=$(k -n "$NS" get hpa boutique -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}')
	printf '  +%3d s  processeur %4s %%  copies voulues %2s, prêtes %2s\n' "$(($(date +%s) - debut))" \
		"${u:-?}" "$(k -n "$NS" get hpa boutique -o jsonpath='{.status.desiredReplicas}')" \
		"$(k -n "$NS" get deployment boutique -o jsonpath='{.status.readyReplicas}')"
}
suit() {
	local fin=$(($(date +%s) + $1))
	while [ "$(date +%s)" -lt "$fin" ]; do ligne; sleep 15; done
}

efface
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k apply -f ../boutique.yaml -f ../../stockage/volume/postgres-pvc.yaml -f hpa.yaml -f charge.yaml >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
until [ -n "$(k -n "$NS" get hpa boutique -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}')" ]; do sleep 5; done

titre "Au repos"
debut=$(date +%s)
ligne

titre "$CLIENTS clients appellent GET /calcul sans arrêt"
k -n "$NS" scale deployment/charge --replicas=$CLIENTS >/dev/null
debut=$(date +%s)
suit 240

titre "Les clients s'arrêtent"
k -n "$NS" scale deployment/charge --replicas=0 >/dev/null
debut=$(date +%s)
suit 180
echo "les décisions de l'HPA (événements) :"
k -n "$NS" get events --field-selector involvedObject.kind=HorizontalPodAutoscaler,reason=SuccessfulRescale \
	--sort-by=.lastTimestamp -o custom-columns='M:.message' --no-headers |
	fold -s -w 74 | sed 's/^New/- New/; s/^/  /; s/ *$//; s/^  \([^-]\)/    \1/'
