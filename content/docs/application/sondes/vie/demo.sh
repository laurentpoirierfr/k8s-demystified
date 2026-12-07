#!/usr/bin/env bash
# Chapitre III.4.1 : vivant ou bloqué, la sonde liveness.
#   make labo-complet && ./demo.sh
#
# Une copie de la boutique se bloque (POST /panne : le processus vit, mais
# plus aucune requête ne reçoit de réponse, sondes comprises).
# A. Sans sonde liveness : que devient la copie bloquée ?
# B. Avec la sonde liveness : en combien de temps est-elle réparée ?
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin. Durée : environ 4 minutes.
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
installe() {
	k apply -f ../boutique.yaml -f ../../stockage/volume/postgres-pvc.yaml >/dev/null
	k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
	k -n "$NS" wait --for=condition=Ready pod/client --timeout=300s >/dev/null
}
# une copie de la boutique, prête ; et son état
une_copie() {
	k -n "$NS" get pods -l app=boutique -o jsonpath='{range .items[*]}{.metadata.name} {.status.containerStatuses[0].ready} {.metadata.deletionTimestamp}{"\n"}{end}' |
		awk '$2 == "true" && $3 == "" {print $1; exit}'
}
etat() { k -n "$NS" get pod "$1" -o jsonpath='prête {.status.containerStatuses[0].ready}, redémarrages {.status.containerStatuses[0].restartCount}, {.status.phase}'; }
adresses_pretes() { k -n "$NS" get endpointslices -l kubernetes.io/service-name=boutique -o jsonpath='{range .items[*].endpoints[?(@.conditions.ready==true)]}{.addresses[0]}{" "}{end}' | wc -w; }
panne() {
	k -n "$NS" exec client -- curl -s --max-time 5 -X POST "http://$(k -n "$NS" get pod "$1" -o jsonpath='{.status.podIP}'):8080/panne"
}
healthz() {
	k -n "$NS" exec client -- curl -s -o /dev/null --max-time 3 -w '%{http_code}' \
		"http://$(k -n "$NS" get pod "$1" -o jsonpath='{.status.podIP}'):8080/healthz" 2>/dev/null || true
}

efface
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done

titre "A. Sans sonde liveness"
installe
k -n "$NS" patch deployment boutique --type=json \
	-p '[{"op":"remove","path":"/spec/template/spec/containers/0/livenessProbe"}]' >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
sleep 5
pod=$(une_copie)
echo "panne de $pod : $(panne "$pod")"
echo "  /healthz : code $(healthz "$pod") (000 : pas de réponse en 3 s)"
for t in 0 30 60 90; do
	[ "$t" -gt 0 ] && sleep 30
	echo "  +${t} s : $(etat "$pod") ; copies dans le Service : $(adresses_pretes)"
done

titre "B. Avec la sonde liveness"
k apply -f ../boutique.yaml >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
sleep 5
pod=$(une_copie)
echo "panne de $pod : $(panne "$pod")"
debut=$(date +%s)
until [ "$(k -n "$NS" get pod "$pod" -o jsonpath='{.status.containerStatuses[0].restartCount}')" = 1 ]; do sleep 0.5; done
redemarre=$(($(date +%s) - debut))
until [ "$(k -n "$NS" get pod "$pod" -o jsonpath='{.status.containerStatuses[0].ready}')" = true ]; do sleep 0.5; done
echo "  redémarré à +${redemarre} s, de nouveau prêt à +$(($(date +%s) - debut)) s"
echo "  $(etat "$pod") ; copies dans le Service : $(adresses_pretes)"
echo "les événements du pod :"
k -n "$NS" get events --field-selector "involvedObject.name=$pod" --sort-by=.lastTimestamp \
	-o custom-columns='RAISON:.reason,MESSAGE:.message' --no-headers |
	grep -E '^(Unhealthy|Killing)' | sed -E 's/ +/ /; s#Get "http://[^"]*": ##; s/ \(Client.Timeout.*//; s/^/  /' |
	cut -c1-78 | uniq
