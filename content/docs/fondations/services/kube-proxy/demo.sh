#!/usr/bin/env bash
# Chapitre II.5.3 : de l'adresse du Service au pod, sur chaque nœud.
#   make labo && ./demo.sh
#
# 1. Les règles que kube-proxy pose sur un nœud pour le Service.
# 2. La répartition de 300 appels entre les copies.
# 3. Le retard des règles de chaque nœud quand un pod s'arrête.
# 4. NodePort : le Service ouvert sur chaque nœud ; LoadBalancer : en attente.
#
# Installe ../adresse/boutique.yaml dans l'espace de noms boutique, supprimé à
# la fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
PROFIL=${PROFIL:-k8s-demystified}
NS=boutique
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
ms() { date +%s%3N; }
noeud() { minikube -p "$PROFIL" ssh -n "$1" -- "$2" | tr -d '\r'; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
efface
k apply -f ../adresse/boutique.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment/postgres deployment/boutique --timeout=300s >/dev/null
k -n "$NS" wait --for=condition=Ready pod/client --timeout=120s >/dev/null
sleep 3
NOEUDS=$(k get nodes -o jsonpath='{.items[*].metadata.name}')
CLIENT=$(k -n "$NS" get pod client -o jsonpath='{.spec.nodeName}')

titre "1. Les règles d'un nœud ($CLIENT)"
echo "adresse du Service : $(k -n "$NS" get service boutique -o jsonpath='{.spec.clusterIP}'):8080"
noeud "$CLIENT" "sudo iptables-save -t nat" | grep 'boutique/boutique:http ->' |
	sed -E 's/.*-> ([0-9.:]+)".*(probability [0-9.]+).*/\1 \2/; s/.*-> ([0-9.:]+)".*/\1 sinon/' |
	LC_ALL=C awk '{ if ($2 == "sinon") print "  vers " $1 " : tout le reste"; else printf "  vers %s : probabilité %.2f\n", $1, $3 }'

titre "2. La répartition de 300 appels"
k -n "$NS" exec client -- sh -c 'for i in $(seq 1 300); do curl -s http://boutique:8080/; echo; done' |
	grep -o '"pod":"[^"]*"' | cut -d'"' -f4 | sort | uniq -c | sed 's/^ */  /'

titre "3. Un pod s'arrête : le retard de chaque nœud"
echo "nœuds : $NOEUDS"
# Pour chaque nœud, une boucle relève toutes les 50 ms si ses règles
# désignent encore le pod. On supprime le pod, on note quand la liste du
# Service le marque non prêt, puis quand chaque nœud retire sa règle.
for essai in 1 2 3 4 5; do
	pod=$(k -n "$NS" get pods -l app=boutique -o jsonpath='{.items[0].metadata.name}')
	ip=$(k -n "$NS" get pod "$pod" -o jsonpath='{.status.podIP}')
	rep=$(mktemp -d)
	for n in $NOEUDS; do
		noeud "$n" "for i in \$(seq 1 100); do echo \$(date +%s%3N) \$(sudo iptables-save -t nat | grep -c -- '-> $ip:8080'); sleep 0.05; done" >"$rep/$n" &
	done
	# la liste du Service, suivie en continu (-w) : chaque changement, horodaté
	# (avec -w, kubectl n'applique « range » qu'au premier objet : on sort le
	# tableau en JSON, et l'on y cherche l'adresse du pod)
	timeout 8 kubectl --context "$CTX" -n "$NS" get endpointslice \
		-l kubernetes.io/service-name=boutique -w -o jsonpath='{.endpoints}{"\n"}' 2>/dev/null |
		while read -r l; do
			e=$(echo "$l" | grep -o "\"$ip\"\],\"conditions\":{\"ready\":[a-z]*" | sed 's/.*://' || true)
			echo "$(ms) ${e:-absent}"
		done >"$rep/liste" &
	sleep 2
	t0=$(ms)
	k -n "$NS" delete pod "$pod" --wait=false >/dev/null
	wait
	liste=$(awk -v t0="$t0" '$1 > t0 && $2 != "true" { print $1 - t0; exit }' "$rep/liste")
	ligne="essai $essai : liste +${liste:-?} ms ; règles des nœuds"
	for n in $NOEUDS; do
		r=$(awk -v t0="$t0" '$1 > t0 && $2 == 0 { print $1 - t0; exit }' "$rep/$n")
		ligne="$ligne +${r:-?}"
	done
	echo "$ligne ms"
	rm -rf "$rep"
	k -n "$NS" wait --for=condition=Available deployment/boutique --timeout=120s >/dev/null
	until [ "$(k -n "$NS" get pods -l app=boutique --no-headers | grep -c Running)" = 3 ] &&
		[ "$(k -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 3 ]; do sleep 1; done
done
echo "(le pod supprimé, lui, sert encore 5 s : DELAI_ARRET)"

titre "4. NodePort et LoadBalancer"
k -n "$NS" expose deployment boutique --name=boutique-np --type=NodePort --port=8080 --target-port=http >/dev/null
port=$(k -n "$NS" get service boutique-np -o jsonpath='{.spec.ports[0].nodePort}')
sleep 3 # le temps que kube-proxy pose les règles
echo "NodePort : le port $port est ouvert sur chaque nœud ; 3 appels par nœud"
for n in $NOEUDS; do
	adr=$(k get node "$n" -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')
	pods=$(k -n "$NS" get pods -l app=boutique --field-selector spec.nodeName="$n" --no-headers 2>/dev/null | wc -l)
	rep=$(for i in 1 2 3; do
		{ curl -s --max-time 2 "http://$adr:$port/" || true; } | grep -o '"pod":"[^"]*"' | cut -d'"' -f4 | sed 's/^boutique-[a-z0-9]*-//' || true
	done | tr '\n' ' ' | sed 's/ $//')
	printf '  %-20s %d copie(s) ; %s:%s -> %s\n' "$n" "$pods" "$adr" "$port" "${rep:-pas de réponse}"
done
k -n "$NS" expose deployment boutique --name=boutique-lb --type=LoadBalancer --port=8080 --target-port=http >/dev/null
sleep 20
echo "LoadBalancer, 20 s après sa création :"
k -n "$NS" get service boutique-lb --no-headers -o custom-columns='SERVICE:.metadata.name,TYPE:.spec.type,ADRESSE-EXTERNE:.status.loadBalancer.ingress[0].ip' |
	sed 's/<none>/(en attente)/; s/^/  /'
