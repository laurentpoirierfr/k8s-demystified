#!/usr/bin/env bash
# Chapitre II.5.1 : le Service, une adresse qui ne change pas.
#   make labo && ./demo.sh
#
# 1. Les pods changent d'adresse en redémarrant ; le Service garde la sienne.
# 2. La liste des pods du Service (EndpointSlice) suit les copies.
# 3. Une étiquette retirée sort un pod du Service.
# 4. Des pods non prêts restent dans la liste, mais ne reçoivent plus rien.
#
# Installe boutique.yaml dans l'espace de noms boutique, supprimé à la fin.
# Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NS=boutique
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
ms() { date +%s%3N; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
pods() {
	k -n "$NS" get pods -l app=boutique --sort-by=.metadata.name \
		-o custom-columns='POD:.metadata.name,IP:.status.podIP' --no-headers | sed 's/^/  /'
}
# les adresses de la liste du Service, avec leur état
liste() {
	k -n "$NS" get endpointslice -l kubernetes.io/service-name=boutique \
		-o jsonpath='{range .items[*].endpoints[*]}{.targetRef.name}{" "}{.addresses[0]}{" prêt="}{.conditions.ready}{"\n"}{end}' |
		sort | awk '{printf "  %-28s %-13s %s\n", $1, $2, $3}'
}
prets() {
	k -n "$NS" get endpointslice -l kubernetes.io/service-name=boutique \
		-o jsonpath='{range .items[*].endpoints[*]}{.conditions.ready}{"\n"}{end}' | grep -c true || true
}
# attend que la liste compte $1 adresses prêtes ; affiche le temps écoulé depuis $2
attend() {
	until [ "$(prets)" = "$1" ]; do sleep 0.1; done
	echo "$1 adresse(s) prête(s) dans la liste, en $(($(ms) - $2)) ms"
}
# 20 appels au Service depuis le pod client : qui répond ?
# Attend d'abord 3 s : les règles réseau des nœuds suivent la liste du
# Service avec un peu de retard (page II.5.3).
sonde() {
	sleep 3
	k -n "$NS" exec client -- sh -c 'for i in $(seq 1 20); do
		curl -sS --max-time 1 http://boutique:8080/ 2>&1 | tr -d "\n"; echo; done' |
		sed -E 's/.*"pod":"([^"]+)".*/\1/; s/^curl: \([0-9]+\) //; s/ after [0-9]+ ms.*//; s/port [0-9]+/port <p>/' |
		sed -E 's/ after [0-9]+ ms//; s/: Could not connect to server//' |
		sort | uniq -c | sed 's/^ */  /'
}
trap efface EXIT
efface
k apply -f boutique.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment/postgres deployment/boutique --timeout=300s >/dev/null
k -n "$NS" wait --for=condition=Ready pod/client --timeout=120s >/dev/null

titre "1. Une adresse stable"
k -n "$NS" get service boutique --no-headers -o custom-columns='SERVICE:.metadata.name,TYPE:.spec.type,ADRESSE:.spec.clusterIP,PORT:.spec.ports[0].port' | sed 's/^/  /'
echo "les pods :"
pods
echo "20 appels à http://boutique:8080/ ; réponses par pod :"
sonde
k -n "$NS" delete pod -l app=boutique --wait=false >/dev/null
sleep 1
k -n "$NS" wait --for=condition=Available deployment/boutique --timeout=120s >/dev/null
until [ "$(k -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 3 ]; do sleep 1; done
echo "après suppression des trois pods, leurs remplaçants :"
pods
echo "adresse du Service : $(k -n "$NS" get service boutique -o jsonpath='{.spec.clusterIP}')"

titre "2. La liste du Service suit les copies"
liste
debut=$(ms)
k -n "$NS" scale deployment/boutique --replicas=5 >/dev/null
attend 5 "$debut"
liste

titre "3. Une étiquette retirée"
isole=$(k -n "$NS" get pods -l app=boutique -o jsonpath='{.items[0].metadata.name}')
k -n "$NS" label pod "$isole" app=en-quarantaine --overwrite >/dev/null
echo "étiquette de $isole : app=en-quarantaine"
until [ "$(k -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 5 ] && [ "$(prets)" = 5 ]; do sleep 0.5; done
echo "pods de l'espace de noms : $(k -n "$NS" get pods --no-headers | grep -vc -e postgres -e client)"
echo "adresses dans la liste : $(prets)"
if liste | grep -q "$isole"; then echo "  $isole : encore dans la liste"; else echo "  $isole : sorti de la liste, mais toujours en marche"; fi

titre "4. Des pods non prêts"
debut=$(ms)
k -n "$NS" scale deployment/postgres --replicas=0 >/dev/null
attend 0 "$debut"
liste
echo "20 appels pendant la panne de la base :"
sonde
debut=$(ms)
k -n "$NS" scale deployment/postgres --replicas=1 >/dev/null
attend 5 "$debut"
echo "20 appels une fois la base revenue :"
sonde
