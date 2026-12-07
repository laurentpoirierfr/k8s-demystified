#!/usr/bin/env bash
# Chapitre III.4.3 : la mauvaise sonde.
#   make labo-complet && ./demo.sh
#
# PostgreSQL s'arrête 150 s, puis revient. Deux réglages de la boutique :
# A. liveness sur /healthz (le processus vit), readiness sur /readyz (prêt,
#    base comprise) : le réglage du chapitre ;
# B. liveness sur /readyz : la sonde de vie dépend de la base ;
# C. la même, sans sonde startup, un réglage naïf très répandu.
# On compte les redémarrages, et le temps de retour une fois la base revenue.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin. Durée : environ 14 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
NS=boutique
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
etat() {
	k -n "$NS" get pods -l app=boutique -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready} {.status.containerStatuses[0].restartCount} {.status.containerStatuses[0].state.waiting.reason}{"\n"}{end}' |
		awk '{p += ($1 == "true"); r += $2; if ($3 != "") a = $3}
			END {printf "copies prêtes %d/2, redémarrages %d%s", p, r, (a != "" ? ", " a : "")}'
}
# PostgreSQL s'arrête 150 s : l'état de la boutique toutes les 30 s, puis le
# temps qu'il lui faut pour revenir une fois la base revenue
panne_de_base() {
	k -n "$NS" scale deployment postgres --replicas=0 >/dev/null
	local debut
	debut=$(date +%s)
	for t in 30 60 90 120 150; do
		until [ $(($(date +%s) - debut)) -ge "$t" ]; do sleep 1; done
		echo "  base arrêtée, +${t} s : $(etat)"
	done
	k -n "$NS" scale deployment postgres --replicas=1 >/dev/null
	k -n "$NS" wait --for=condition=Available deployment/postgres --timeout=300s >/dev/null
	debut=$(date +%s)
	until [ "$(k -n "$NS" get deployment boutique -o jsonpath='{.status.readyReplicas}')" = 2 ]; do sleep 1; done
	echo "  base revenue : 2 copies prêtes en $(($(date +%s) - debut)) s ; $(etat)"
}

efface
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k apply -f ../boutique.yaml -f ../../stockage/volume/postgres-pvc.yaml >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null

titre "A. liveness /healthz, readiness /readyz"
echo "  au départ : $(etat)"
panne_de_base

titre "B. liveness /readyz : la sonde de vie dépend de la base"
k -n "$NS" patch deployment boutique --type=json \
	-p '[{"op":"replace","path":"/spec/template/spec/containers/0/livenessProbe/httpGet/path","value":"/readyz"}]' >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
sleep 5
echo "  au départ : $(etat)"
panne_de_base

titre "C. liveness /readyz, sans sonde startup"
k -n "$NS" patch deployment boutique --type=json \
	-p '[{"op":"remove","path":"/spec/template/spec/containers/0/startupProbe"}]' >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
sleep 5
echo "  au départ : $(etat)"
panne_de_base
