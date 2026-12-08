#!/usr/bin/env bash
# Chapitre III.5.1 : réserver, les requests.
#   make labo-complet && ./demo.sh
#
# 1. Ce que chaque nœud peut offrir (allocatable), et ce qui est déjà réservé.
# 2. La boutique réserve 100m de processeur et 64 Mi par copie : ce qu'elle
#    consomme vraiment, au repos.
# 3. Une copie qui demande 4 processeurs : aucun nœud ne les a.
# 4. 20 copies qui demandent 500m chacune, sans rien consommer : combien
#    trouvent une place ?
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
# processeur et mémoire réservés sur chaque nœud, d'après kubectl describe
reserve() {
	echo "  NOEUD         OFFERT      PROCESSEUR    MEMOIRE"
	for n in $(k get nodes -o name); do
		{
			k get "$n" -o jsonpath='{.metadata.name} {.status.allocatable.cpu} {.status.allocatable.memory}{"\n"}'
			k describe "$n" | awk '/Allocated resources/{f=1} f && ($1=="cpu" || $1=="memory"){print $2, $3}'
		} | LC_ALL=C awk '
			function mi(v) {   # une quantité de mémoire, en Mi
				if (v ~ /Ki$/) return v / 1024; if (v ~ /Mi$/) return v + 0
				if (v ~ /Gi$/) return v * 1024; return v / 1048576 }
			NR == 1 {nom = $1; c = $2; if (c ~ /m$/) c = c / 1000; m = mi($3)}
			NR == 2 {cpu = $1 " " $2}
			NR == 3 {mem = sprintf("%dMi %s", mi($1), $2)}
			END {printf "  %-13s %-11s %-13s %s\n", nom, sprintf("%sc %.1fGi", c, m / 1024), cpu, mem}'
	done
}

efface
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done

titre "1. Ce que les nœuds offrent, et ce qui est déjà réservé (requests)"
reserve

titre "2. La boutique : 2 copies, 100m et 64Mi réservés chacune"
k apply -f ../boutique.yaml -f ../../stockage/volume/postgres-pvc.yaml >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
k -n "$NS" get pods -l app=boutique -o custom-columns='POD:.metadata.name,QOS:.status.qosClass,NOEUD:.spec.nodeName' | sed 's/^/  /'
echo "  postgres : QoS $(k -n "$NS" get pods -l app=postgres -o jsonpath='{.items[0].status.qosClass}') (aucune request, aucune limit)"
sleep 60   # metrics-server mesure toutes les 15 s environ ; on le laisse voir
echo "  consommation au repos (kubectl top) :"
k -n "$NS" top pods -l app=boutique --no-headers | awk '{printf "    %s : processeur %s, mémoire %s\n", $1, $2, $3}'

titre "3. Une copie qui demande 4 processeurs"
k -n "$NS" run gourmande --image=ghcr.io/laurentpoirierfr/boutique:0.4.0 \
	--overrides='{"spec":{"containers":[{"name":"gourmande","image":"ghcr.io/laurentpoirierfr/boutique:0.4.0","resources":{"requests":{"cpu":"4"}}}]}}' >/dev/null
sleep 10
echo "  gourmande : $(k -n "$NS" get pod gourmande -o jsonpath='{.status.phase}')"
k -n "$NS" get events --field-selector involvedObject.name=gourmande,reason=FailedScheduling \
	-o jsonpath='{.items[0].message}' | fold -s -w 74 | sed 's/^/    /; s/ *$//'
echo
k -n "$NS" delete pod gourmande --wait=false >/dev/null

titre "4. 20 copies qui réservent 500m chacune, sans rien faire"
k -n "$NS" scale deployment/boutique --replicas=0 >/dev/null
k -n "$NS" set resources deployment/boutique --requests=cpu=500m >/dev/null
k -n "$NS" scale deployment/boutique --replicas=20 >/dev/null
sleep 45
k -n "$NS" get pods -l app=boutique --no-headers |
	awk '{n[$3]++} END {for (s in n) printf "  %s : %d\n", s, n[s]}' | sort
echo "  copies placées, par nœud :"
k -n "$NS" get pods -l app=boutique --field-selector=status.phase!=Pending -o jsonpath='{range .items[*]}{.spec.nodeName}{"\n"}{end}' |
	sort | uniq -c | awk '{printf "    %s : %d\n", $2, $1}'
reserve
