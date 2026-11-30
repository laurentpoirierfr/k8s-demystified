#!/usr/bin/env bash
# Chapitre II.1.2 : un navire du labo, vu de près.
#   make labo && ./demo.sh
#
# 1. Ce qu'un nœud annonce : capacité et part allouable.
# 2. Sur le nœud : kubelet, containerd et les conteneurs qu'ils font tourner.
# 3. Le battement de cœur du nœud (Lease).
# 4. kube-proxy : un Service, ce sont des règles réseau sur chaque nœud.
#
# Crée l'espace de noms demo-noeud, supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NOEUD=${NOEUD:-k8s-demystified-m02}
NS=demo-noeud
k() { kubectl --context "$CTX" "$@"; }
sur() { minikube -p "$CTX" ssh -n "$NOEUD" -- "$@" | tr -d '\r'; } # minikube ssh renvoie des fins de ligne \r\n
trap 'k delete namespace "$NS" --wait=false >/dev/null 2>&1 || true' EXIT
titre() { printf '\n== %s\n' "$1"; }

k delete namespace "$NS" --wait=true >/dev/null 2>&1 || true
k create namespace "$NS" >/dev/null
# deux copies de la boutique, toutes deux sur le nœud observé
k -n "$NS" create deployment boutique --image=ghcr.io/laurentpoirierfr/boutique:0.1.0 --replicas=2 \
	--dry-run=client -o yaml |
	python3 -c "import sys; print(sys.stdin.read().replace('    spec:\n', '    spec:\n      nodeName: $NOEUD\n', 1))" |
	k -n "$NS" create -f - >/dev/null
k -n "$NS" expose deployment boutique --port=8080 >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=180s >/dev/null 2>&1 || true

titre "1. Ce qu'annonce le nœud $NOEUD"
k get node "$NOEUD" -o go-template='{{range $k, $v := .status.capacity}}{{if or (eq $k "cpu") (eq $k "memory") (eq $k "pods")}}{{printf "  capacité   %-8s %s\n" $k $v}}{{end}}{{end}}{{range $k, $v := .status.allocatable}}{{if or (eq $k "cpu") (eq $k "memory") (eq $k "pods")}}{{printf "  allouable  %-8s %s\n" $k $v}}{{end}}{{end}}'
k get node "$NOEUD" -o jsonpath='  noyau {.status.nodeInfo.kernelVersion}, runtime {.status.nodeInfo.containerRuntimeVersion}, kubelet {.status.nodeInfo.kubeletVersion}{"\n"}'

titre "2. Sur le nœud : les services et les conteneurs"
sur "systemctl is-active kubelet containerd" | paste -sd' ' | awk '{print "  kubelet : " $1 ", containerd : " $2}'
echo "  conteneurs (sudo crictl ps) :"
sur "sudo crictl ps -o json" | python3 -c '
import json, sys
lignes = []
for c in json.load(sys.stdin)["containers"]:
    lab = c["labels"]
    ns, nom = lab["io.kubernetes.pod.namespace"], lab["io.kubernetes.container.name"]
    lignes.append("    %-12s %-14s %s" % (ns, nom, c["state"].replace("CONTAINER_", "").lower()))
print("\n".join(sorted(lignes)))'

titre "3. Le battement de cœur du nœud"
r1=$(k -n kube-node-lease get lease "$NOEUD" -o jsonpath='{.spec.renewTime}')
sleep 12
r2=$(k -n kube-node-lease get lease "$NOEUD" -o jsonpath='{.spec.renewTime}')
echo "  bail renouvelé à  $r1"
echo "  puis à            $r2"
echo "  intervalle : $(python3 -c "from datetime import datetime as d; f='%Y-%m-%dT%H:%M:%S.%fZ'; print(round((d.strptime('$r2',f)-d.strptime('$r1',f)).total_seconds(),1))") s"

titre "4. kube-proxy : le Service boutique, en règles réseau"
ip=$(k -n "$NS" get service boutique -o jsonpath='{.spec.clusterIP}')
echo "  adresse du Service : $ip:8080"
echo "  copies derrière lui : $(k -n "$NS" get endpointslices -l kubernetes.io/service-name=boutique -o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]} {end}')"
echo "  règles iptables qui le mentionnent sur $NOEUD : $(sur "sudo iptables-save" | grep -c "$NS/boutique")"
for n in $(k get nodes -o name | sed 's#node/##'); do
	[ "$n" = "$NOEUD" ] && continue
	echo "  et sur $n, qui ne porte aucune copie : $(minikube -p "$CTX" ssh -n "$n" -- "sudo iptables-save" | grep -c "$NS/boutique")"
done
