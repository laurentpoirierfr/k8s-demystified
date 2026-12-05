#!/usr/bin/env bash
# Chapitre II.4.1 : Deployment, ReplicaSet, pods.
#   make labo && ./demo.sh
#
# 1. Qui possède qui : le pod pointe vers son ReplicaSet, qui pointe vers son
#    Deployment (ownerReferences).
# 2. Passer à l'échelle ne crée pas de nouveau ReplicaSet.
# 3. Un ReplicaSet supprimé est recréé par le Deployment.
#
# Utilise le manifeste du chapitre (../mise-a-jour/boutique.yaml) et
# l'espace de noms boutique, supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NS=boutique
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
ms() { echo $((($(date +%s%N) - $1) / 1000000)); }
actifs() { k -n "$NS" get pods -l app=boutique -o go-template='{{range .items}}{{if not .metadata.deletionTimestamp}}{{.metadata.name}}{{"\n"}}{{end}}{{end}}' | grep -c . || true; }
attend() { until [ "$(actifs)" -eq "$1" ] && [ "$(k -n "$NS" get deployment boutique -o jsonpath='{.status.readyReplicas}')" = "$1" ]; do sleep 0.2; done; }
rs() { k -n "$NS" get replicasets -l app=boutique -o custom-columns='REPLICASET:.metadata.name,VOULUES:.spec.replicas,PRÊTES:.status.readyReplicas' --no-headers | sed 's/^/  /'; }
trap efface EXIT
efface
k apply -f ../mise-a-jour/boutique.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment/postgres deployment/boutique --timeout=300s >/dev/null
attend 4

titre "1. Qui possède qui"
pod=$(k -n "$NS" get pods -l app=boutique -o jsonpath='{.items[0].metadata.name}')
proprio() { k -n "$NS" get "$1" "$2" -o jsonpath='{.metadata.ownerReferences[0].kind}/{.metadata.ownerReferences[0].name}'; }
rsnom=$(proprio pod "$pod" | cut -d/ -f2)
echo "pod $pod"
echo "  appartient à ReplicaSet $rsnom"
echo "  qui appartient à $(proprio replicaset "$rsnom")"
echo "étiquette ajoutée aux pods : pod-template-hash=$(k -n "$NS" get pod "$pod" -o jsonpath='{.metadata.labels.pod-template-hash}')"

titre "2. Passer à l'échelle"
for n in 8 2; do
	debut=$(date +%s%N)
	k -n "$NS" scale deployment/boutique --replicas="$n" >/dev/null
	attend "$n"
	echo "$n copies en $(ms "$debut") ms ; ReplicaSets :"
	rs
done

titre "3. Supprimer le ReplicaSet"
avant=$(k -n "$NS" get replicaset "$rsnom" -o jsonpath='{.metadata.uid}')
debut=$(date +%s%N)
k -n "$NS" delete replicaset "$rsnom" --wait=false >/dev/null
until apres=$(k -n "$NS" get replicaset "$rsnom" -o jsonpath='{.metadata.uid}' 2>/dev/null) && [ -n "$apres" ] && [ "$apres" != "$avant" ]; do sleep 0.1; done
attend 2
echo "recréé, même nom, nouvel uid ; 2 copies prêtes en $(ms "$debut") ms"
rs
