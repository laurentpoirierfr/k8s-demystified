#!/usr/bin/env bash
# Chapitre I.3.2 : ce que fait un orchestrateur, dans le labo Kubernetes.
#   make labo && ./demo.sh
#
# La boutique (image publiée sur GHCR) et sa base sont lancées par des
# commandes impératives ; le chapitre II.2 dira pourquoi on préfère des
# fichiers. Six gestes :
#   1. placer trois copies sur les nœuds ;
#   2. remplacer une copie supprimée ;
#   3. passer de trois à six copies ;
#   4. vider un nœud pour maintenance ;
#   5. répartir les requêtes entre les copies (Service) ;
#   6. déployer une nouvelle version, puis revenir en arrière.
#
# Tout se passe dans l'espace de noms demo-orchestration, supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NS=demo-orchestration
IMAGE=ghcr.io/laurentpoirierfr/boutique:0.1.0
PG=docker.io/library/postgres:18-alpine
NOEUD=${NOEUD:-k8s-demystified-m03}

k() { kubectl --context "$CTX" -n "$NS" "$@"; }
nettoie() {
	kubectl --context "$CTX" uncordon "$NOEUD" >/dev/null 2>&1 || true
	kubectl --context "$CTX" delete namespace "$NS" --wait=false >/dev/null 2>&1 || true
}
trap nettoie EXIT
titre() { printf '\n== %s\n' "$1"; }
ms() { echo $((($(date +%s%N) - $1) / 1000000)); }
# pods actifs de la boutique (ceux en cours d'arrêt sont ignorés) : nom nœud
actifs() {
	k get pods -l app=boutique -o go-template='{{range .items}}{{if not .metadata.deletionTimestamp}}{{.metadata.name}} {{.spec.nodeName}}{{"\n"}}{{end}}{{end}}'
}
# attend que les seuls pods actifs soient les N copies prêtes
attend() {
	k rollout status deployment/boutique --timeout=300s >/dev/null
	until [ "$(actifs | wc -l)" -eq "$1" ]; do sleep 0.2; done
}
pods() { { echo "POD NŒUD"; actifs | sort -k2,2 -k1,1; } | column -t; }
repartition() { actifs | awk '{print $2}' | sort | uniq -c | awk '{printf "%s : %s copie(s)   ", $2, $1} END {print ""}'; }

kubectl --context "$CTX" delete namespace "$NS" --wait=true >/dev/null 2>&1 || true
kubectl --context "$CTX" create namespace "$NS" >/dev/null
echo "Cluster : $(kubectl --context "$CTX" version -o json | python3 -c 'import json,sys; print(json.load(sys.stdin)["serverVersion"]["gitVersion"])'), \
$(kubectl --context "$CTX" get nodes --no-headers | wc -l) nœuds"

# La base, puis la boutique
k run postgres --image="$PG" --env=POSTGRES_PASSWORD=demo --port=5432 >/dev/null
k expose pod postgres --port=5432 >/dev/null
k wait --for=condition=Ready pod/postgres --timeout=180s >/dev/null

titre "1. Placer trois copies"
debut=$(date +%s%N)
k create deployment boutique --image="$IMAGE" --replicas=3 --port=8080 --dry-run=client -o yaml |
	kubectl set env --local -f - PGHOST=postgres PGUSER=postgres PGPASSWORD=demo -o yaml |
	k create -f - >/dev/null
attend 3
echo "3 copies prêtes en $(ms "$debut") ms"
pods

titre "2. Une copie disparaît"
avant=$(actifs | awk '{print $1}')
victime=$(echo "$avant" | head -1)
debut=$(date +%s%N)
k delete pod "$victime" --wait=false >/dev/null
until nouveau=$(actifs | awk '{print $1}' | grep -vxF "$avant"); do sleep 0.1; done
echo "supprimée : $victime"
echo "remplaçante créée en $(ms "$debut") ms : $nouveau"
k wait --for=condition=Ready "pod/$nouveau" --timeout=120s >/dev/null
echo "remplaçante prête en $(ms "$debut") ms"
attend 3
pods
echo
echo "Qui l'a recréée ? (événements du contrôleur)"
k get events --field-selector reason=SuccessfulCreate --sort-by=.lastTimestamp \
	-o custom-columns='SOURCE:.source.component,MESSAGE:.message' | tail -1

titre "3. De trois à six copies"
debut=$(date +%s%N)
k scale deployment/boutique --replicas=6 >/dev/null
attend 6
echo "6 copies prêtes en $(ms "$debut") ms"
repartition

titre "4. Vider un nœud pour maintenance ($NOEUD)"
echo "PostgreSQL tourne sur : $(k get pod postgres -o jsonpath='{.spec.nodeName}')"
if [ "$(k get pod postgres -o jsonpath='{.spec.nodeName}')" = "$NOEUD" ]; then
	echo "\$ kubectl drain $NOEUD --ignore-daemonsets"
	kubectl --context "$CTX" drain "$NOEUD" --ignore-daemonsets --timeout=30s 2>&1 |
		grep -oE 'cannot delete Pods that declare no controller|[a-z-]+/postgres' | sort -u | sed 's/^/  refusé : /' || true
fi
debut=$(date +%s%N)
kubectl --context "$CTX" drain "$NOEUD" --pod-selector=app=boutique --ignore-daemonsets --timeout=180s >/dev/null 2>&1
attend 6
echo "copies de la boutique déplacées et prêtes ailleurs en $(ms "$debut") ms"
repartition
kubectl --context "$CTX" get node "$NOEUD" --no-headers | awk '{print "état du nœud : " $2}'
kubectl --context "$CTX" uncordon "$NOEUD" >/dev/null
echo "nœud remis en service ; les copies ne reviennent pas d'elles-mêmes :"
repartition

titre "5. Une adresse pour toutes les copies (Service)"
k expose deployment boutique --port=8080 >/dev/null
k run client --image=docker.io/curlimages/curl:8.17.0 --restart=Never --command -- \
	sh -c 'n=0; until curl -sf -o /dev/null --max-time 1 http://boutique:8080/healthz; do n=$((n+1)); sleep 0.1; done
	       echo "attente $n"; for i in $(seq 1 60); do curl -s http://boutique:8080/; done' >/dev/null
k wait --for=jsonpath='{.status.phase}'=Succeeded pod/client --timeout=180s >/dev/null
echo "essais refusés avant que le Service réponde : $(k logs client | awk '/^attente/ {print $2}')"
echo "puis 60 requêtes vers http://boutique:8080/, réparties ainsi :"
k logs client | grep '"pod"' | sed -E 's/.*"pod":"([^"]*)".*/\1/' | sort | uniq -c | sort -rn |
	awk '{printf "  %2d  %s\n", $1, $2; t += $1} END {printf "  total : %d réponses\n", t}'

titre "6. Nouvelle version, puis retour en arrière"
k scale deployment/boutique --replicas=3 >/dev/null
attend 3
debut=$(date +%s%N)
k set env deployment/boutique LOG_LEVEL=DEBUG >/dev/null # tout changement du modèle de pod = nouvelle version
k rollout status deployment/boutique --timeout=300s >/dev/null
echo "nouvelle version déployée en $(ms "$debut") ms"
k rollout history deployment/boutique | sed -n '3,$p' | awk 'NF {print "  révision " $1}'
debut=$(date +%s%N)
k rollout undo deployment/boutique >/dev/null
k rollout status deployment/boutique --timeout=300s >/dev/null
echo "retour à la version précédente en $(ms "$debut") ms"
niveau=$(k get deployment boutique -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="LOG_LEVEL")].value}')
echo "LOG_LEVEL dans le modèle de pod : ${niveau:-(absent)}"
k rollout history deployment/boutique | sed -n '3,$p' | awk 'NF {print "  révision " $1}' | paste -sd' ' | sed 's/^/historique :/'
