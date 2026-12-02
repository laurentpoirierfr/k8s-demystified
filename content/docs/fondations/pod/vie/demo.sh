#!/usr/bin/env bash
# Chapitre II.3.2 : la vie d'un pod.
#   make labo && ./demo.sh
#
# 1. Un conteneur d'initialisation attend la base ; la boutique démarre après.
# 2. Un conteneur qui échoue sans cesse : redémarrages espacés de plus en plus.
# 3. Les trois politiques de redémarrage, sur un conteneur qui échoue ou réussit.
#
# Crée l'espace de noms demo-vie, supprimé à la fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NS=demo-vie
ALPINE=docker.io/library/alpine:3.22
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
efface
k create namespace "$NS" >/dev/null

titre "1. Un conteneur d'initialisation"
debut=$(date +%s)
k apply -f boutique-init.yaml >/dev/null
avant=""
base_lancee=0
while :; do
	statut=$(k -n "$NS" get pod boutique-init --no-headers 2>/dev/null | awk '{print $3}')
	t=$(($(date +%s) - debut))
	if [ "$statut" != "$avant" ]; then
		printf '  %3d s  %s\n' "$t" "$statut"
		avant=$statut
	fi
	if [ "$base_lancee" = 0 ] && [ "$t" -ge 15 ]; then
		printf '  %3d s  (on lance enfin la base)\n' "$t"
		k -n "$NS" create deployment postgres --image=docker.io/library/postgres:18-alpine --port=5432 \
			--dry-run=client -o yaml |
			kubectl set env --local -f - POSTGRES_PASSWORD=demo -o yaml | k -n "$NS" create -f - >/dev/null
		k -n "$NS" expose deployment postgres --port=5432 >/dev/null
		base_lancee=1
	fi
	[ "$statut" = Running ] && break
	sleep 1
done
echo "journal du conteneur d'initialisation :"
k -n "$NS" logs boutique-init -c attend-postgres | uniq -c | awk '{c=$1; $1=""; printf "  %s (x%d)\n", substr($0, 2), c}'

titre "2. Un conteneur qui échoue sans cesse (restartPolicy: Always)"
k -n "$NS" run echoue --image="$ALPINE" --restart=Always --command -- sh -c 'sleep 1; exit 1' >/dev/null
debut=$(date +%s)
avant=0
while [ $(($(date +%s) - debut)) -lt 150 ]; do
	n=$(k -n "$NS" get pod echoue -o jsonpath='{.status.containerStatuses[0].restartCount}' 2>/dev/null)
	if [ -n "$n" ] && [ "$n" != "$avant" ]; then
		t=$(($(date +%s) - debut))
		printf '  %3d s  redémarrage n° %s  (%s s après le précédent)\n' "$t" "$n" "$((t - ${dernier:-0}))"
		dernier=$t
		avant=$n
	fi
	sleep 1
done
k -n "$NS" get pod echoue --no-headers | awk '{print "  après 150 s : statut " $3 ", " $4 " redémarrages"}'
k -n "$NS" get pod echoue -o jsonpath='{.status.containerStatuses[0].state}' | grep -oE '^\{"[a-z]+"' |
	tr -d '{"' | sed 's/^/  état du conteneur pendant l attente : /'
k -n "$NS" get events --field-selector involvedObject.name=echoue,reason=BackOff \
	-o jsonpath='{range .items[*]}  événement {.reason} (x{.count}) : {.message}{"\n"}{end}' | cut -c1-78

titre "3. Les politiques de redémarrage"
for politique in Always OnFailure Never; do
	for code in 0 1; do
		nom=$(echo "p-$politique-$code" | tr 'A-Z' 'a-z')
		k -n "$NS" run "$nom" --image="$ALPINE" --restart="$politique" --command -- sh -c "sleep 2; exit $code" >/dev/null 2>&1 ||
			k -n "$NS" create -f - >/dev/null <<YAML
apiVersion: v1
kind: Pod
metadata: {name: $nom}
spec:
  restartPolicy: $politique
  containers: [{name: c, image: $ALPINE, command: [sh, -c, "sleep 2; exit $code"]}]
YAML
	done
done
sleep 30
printf '  %-11s %-6s %-18s %s\n' "politique" "sortie" "statut" "redémarrages"
for politique in Always OnFailure Never; do
	for code in 0 1; do
		nom=$(echo "p-$politique-$code" | tr 'A-Z' 'a-z')
		k -n "$NS" get pod "$nom" --no-headers | awk -v p="$politique" -v c="$code" '{printf "  %-11s %-6s %-18s %s\n", p, c, $3, $4}'
	done
done
