#!/usr/bin/env bash
# Chapitre III.4.2 : un démarrage lent, la sonde startup.
#   make labo-complet && ./demo.sh
#
# La boutique met 60 s à démarrer (DEMARRAGE_LENT=60s : un cache à charger,
# des migrations…). Pendant ce temps, /healthz répond 503.
# A. Sonde liveness seule : la boutique démarre-t-elle ?
# B. Sonde startup devant la liveness : en combien de temps est-elle prête ?
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin. Durée : environ 6 minutes.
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
# l'état des copies de la boutique : prêtes, redémarrages, raison d'attente
etat() {
	k -n "$NS" get pods -l app=boutique -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready} {.status.containerStatuses[0].restartCount} {.status.containerStatuses[0].state.waiting.reason}{"\n"}{end}' |
		awk '{p += ($1 == "true"); r += $2; if ($3 != "") a = $3}
			END {printf "copies prêtes %d/2, redémarrages %d%s", p, r, (a != "" ? ", " a : "")}'
}
# modifie la boutique, à 0 copie : rien ne démarre avant le passage à 2
sans_startup() {
	k -n "$NS" patch deployment boutique --type=json \
		-p '[{"op":"remove","path":"/spec/template/spec/containers/0/startupProbe"}]' >/dev/null
}
avec_startup() {
	k -n "$NS" patch deployment boutique --type=json -p '[{"op":"add",
		"path":"/spec/template/spec/containers/0/startupProbe",
		"value":{"httpGet":{"path":"/healthz","port":8080},"periodSeconds":5,"failureThreshold":30}}]' >/dev/null
}
arrete() {
	k -n "$NS" scale deployment boutique --replicas=0 >/dev/null
	until [ "$(k -n "$NS" get pods -l app=boutique --no-headers 2>/dev/null | wc -l)" = 0 ]; do sleep 1; done
}
suit() {
	local debut=$1
	for t in 30 60 90 120 150 180; do
		until [ $(($(date +%s) - debut)) -ge "$t" ]; do sleep 1; done
		echo "  +${t} s : $(etat)"
	done
}

efface
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k apply -f ../boutique.yaml -f ../../stockage/volume/postgres-pvc.yaml >/dev/null
arrete
k -n "$NS" wait --for=condition=Available deployment/postgres --timeout=300s >/dev/null
k -n "$NS" set env deployment/boutique DEMARRAGE_LENT=60s >/dev/null

titre "A. Sonde liveness seule (5 s × 3 échecs), démarrage de 60 s"
sans_startup
debut=$(date +%s)
k -n "$NS" scale deployment boutique --replicas=2 >/dev/null
suit "$debut"
arrete

titre "B. Sonde startup (5 s × 30 essais), puis liveness, démarrage de 60 s"
avec_startup
debut=$(date +%s)
k -n "$NS" scale deployment boutique --replicas=2 >/dev/null
until [ "$(k -n "$NS" get deployment boutique -o jsonpath='{.status.readyReplicas}')" = 2 ]; do sleep 1; done
echo "  2 copies prêtes à +$(($(date +%s) - debut)) s : $(etat)"
