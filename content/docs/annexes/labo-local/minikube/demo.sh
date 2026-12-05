#!/usr/bin/env bash
# Annexe C.1 : le labo léger, vu de près.
#   make labo && ./demo.sh
#
# 1. Les versions du livre (versions.env).
# 2. Les nœuds du cluster, leur rôle et le control plane réservé.
# 3. Sur la machine : chaque nœud est un conteneur Podman.
# 4. Ce que le labo n'a pas : pas d'adresse LoadBalancer, un stockage local.
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)
# shellcheck source=/dev/null
source "$racine/versions.env"

CTX=${CTX:-k8s-demystified}
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }

titre "1. Versions"
echo "Kubernetes $KUBERNETES_VERSION, minikube $(minikube version --short), pilote $(minikube -p "$CTX" profile list -o json | python3 -c 'import json,sys; print([p for p in json.load(sys.stdin)["valid"] if p["Name"] == "'"$CTX"'"][0]["Config"]["Driver"])')"

titre "2. Les nœuds"
k get nodes -o custom-columns='NŒUD:.metadata.name,IP:.status.addresses[0].address,VERSION:.status.nodeInfo.kubeletVersion,RUNTIME:.status.nodeInfo.containerRuntimeVersion'
echo "réservé au control plane : $(k get node "$CTX" -o jsonpath='{.spec.taints[0].key}:{.spec.taints[0].effect}')"
echo "ajoutés par minikube : $(k -n kube-system get pods --no-headers | awk '{print $1}' | grep -oE '^(metrics-server|storage-provisioner)' | sort -u | paste -sd' ')"

titre "3. Sur la machine : un conteneur par nœud"
sudo -n podman ps --filter "name=$CTX" --format '{{.Names}}\t{{.Image}}' | sort | sed 's/^/  /'

titre "4. Ce que le labo léger n'a pas"
efface() {
	k delete namespace demo-labo --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace demo-labo >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
efface
k create namespace demo-labo >/dev/null
k -n demo-labo create service loadbalancer essai --tcp=80:8080 >/dev/null
sleep 10
ip=$(k -n demo-labo get service essai -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
echo "Service LoadBalancer, 10 s après : EXTERNAL-IP = ${ip:-(aucune, en attente)}"
echo "StorageClass par défaut : $(k get storageclass -o jsonpath='{range .items[?(@.metadata.annotations.storageclass\.kubernetes\.io/is-default-class=="true")]}{.metadata.name} ({.provisioner}){end}')"
