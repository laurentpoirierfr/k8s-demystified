#!/usr/bin/env bash
# Chapitre II.1.1 : la capitainerie du labo.
#   make labo && ./demo.sh
#
# 1. Les composants du control plane, et où ils tournent.
# 2. kubectl ne parle qu'au serveur d'API, en HTTP.
# 3. Tout l'état du cluster est rangé dans etcd.
# 4. Une ressource créée apparaît dans etcd ; ce que voit le serveur d'API.
#
# Crée l'espace de noms demo-architecture, supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
CP=${CP:-k8s-demystified} # le nœud du control plane
NS=demo-architecture
k() { kubectl --context "$CTX" "$@"; }
etcdctl() {
	k -n kube-system exec "etcd-$CP" -- etcdctl --endpoints=https://127.0.0.1:2379 \
		--cacert=/var/lib/minikube/certs/etcd/ca.crt \
		--cert=/var/lib/minikube/certs/etcd/server.crt \
		--key=/var/lib/minikube/certs/etcd/server.key "$@"
}
trap 'k delete namespace "$NS" --wait=false >/dev/null 2>&1 || true' EXIT
titre() { printf '\n== %s\n' "$1"; }

k delete namespace "$NS" --wait=true >/dev/null 2>&1 || true
echo "Cluster : $(k version -o json | python3 -c 'import json,sys; print(json.load(sys.stdin)["serverVersion"]["gitVersion"])')"

titre "1. Les composants du control plane"
k -n kube-system get pods -l tier=control-plane \
	-o custom-columns='COMPOSANT:.metadata.labels.component,NŒUD:.spec.nodeName,ÉTAT:.status.phase'
echo
echo "Ils sont lancés par le kubelet du nœud, depuis des fichiers (pods statiques) :"
minikube -p "$CTX" ssh -n "$CP" -- ls /etc/kubernetes/manifests | tr -d '\r' | tr -s ' \t' '\n' | grep . | sed 's/^/  /'

titre "2. kubectl ne parle qu'au serveur d'API"
echo "\$ kubectl get nodes -v=6"
k get nodes -v=6 2>&1 | grep '"Response"' |
	sed -E 's/.*verb="([A-Z]+)" url="https:\/\/[^/]+([^"?]*)[^"]*" status="([^"]*)".*/  \1 \2  →  \3/'
echo "serveur d'API : $(k config view --minify -o jsonpath='{.clusters[0].cluster.server}')"

titre "3. Tout l'état est dans etcd"
echo "etcd $(etcdctl version | head -1 | awk '{print $3}'), $(etcdctl get /registry --prefix --keys-only | grep -c .) clés sous /registry"
echo "types les plus nombreux :"
etcdctl get /registry --prefix --keys-only | grep . | awk -F/ '{print $3}' | sort | uniq -c | sort -rn | head -8 |
	awk '{printf "  %4d  %s\n", $1, $2}'

titre "4. Une ressource créée arrive dans etcd"
k create namespace "$NS" >/dev/null
k -n "$NS" create deployment boutique --image=ghcr.io/laurentpoirierfr/boutique:0.1.0 --replicas=2 >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=180s >/dev/null 2>&1 || true
echo "clés de l'espace de noms $NS :"
etcdctl get /registry --prefix --keys-only | grep "/$NS/" |
	sed -E 's#(/registry/events/[^/]+/).*#\1…#; s/(boutique-[0-9a-z]+)-[0-9a-z]{5}$/\1-xxxxx/' | sort | uniq -c |
	awk '{printf "  %s%s\n", $2, ($1 > 1 ? "   (" $1 " clés)" : "")}'
echo
taille=$(etcdctl get "/registry/deployments/$NS/boutique" --print-value-only | wc -c)
echo "valeur du Deployment boutique dans etcd : $taille octets, format :"
etcdctl get "/registry/deployments/$NS/boutique" --print-value-only | head -c 4 | od -An -c | sed 's/^ */  /'
echo "  (« k8s » suivi d'un octet nul : le format binaire protobuf de Kubernetes)"
