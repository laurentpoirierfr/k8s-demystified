#!/usr/bin/env bash
# Chapitre II.3.1 : ce que partagent les conteneurs d'un pod.
#   make labo && ./demo.sh
#
# 1. Une seule adresse IP et un seul nom de machine pour les trois conteneurs.
# 2. Le client joint la boutique par localhost.
# 3. Le volume emptyDir : ce que le client écrit, l'outil le lit.
# 4. Sur le nœud : un conteneur « pause » de plus, qui porte le réseau du pod.
#
# Crée l'espace de noms demo-pod, supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NS=demo-pod
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
efface
k create namespace "$NS" >/dev/null
k apply -f pod.yaml >/dev/null
k -n "$NS" wait --for=condition=Ready pod/trois-conteneurs --timeout=180s >/dev/null
sleep 5 # quelques appels du client

titre "1. Une adresse, un nom"
echo "IP du pod (kubectl)     : $(k -n "$NS" get pod trois-conteneurs -o jsonpath='{.status.podIP}')"
echo "IP vue par « outil »    : $(k -n "$NS" exec trois-conteneurs -c outil -- sh -c "ip -4 -o addr show eth0 | awk '{print \$4}' | cut -d/ -f1")"
echo "nom vu par « outil »    : $(k -n "$NS" exec trois-conteneurs -c outil -- hostname)"
echo "nom vu par « boutique » : $(k -n "$NS" exec trois-conteneurs -c client -- curl -s localhost:8080/ | sed -E 's/.*"pod":"([^"]*)".*/\1/')"

titre "2. Le client joint la boutique par localhost"
echo "\$ curl http://localhost:8080/   (depuis le conteneur client)"
k -n "$NS" exec trois-conteneurs -c client -- curl -s http://localhost:8080/ | sed 's/^/  /'

titre "3. Un volume partagé"
echo "écrit par « client », lu par « outil » dans /partage/reponses.log :"
k -n "$NS" exec trois-conteneurs -c outil -- sh -c 'wc -l < /partage/reponses.log | sed "s/^/  lignes : /"; tail -1 /partage/reponses.log | sed "s/^/  dernière : /"'

titre "4. Sur le nœud"
noeud=$(k -n "$NS" get pod trois-conteneurs -o jsonpath='{.spec.nodeName}')
sur() { minikube -p "$CTX" ssh -n "$noeud" -- "$@" | tr -d '\r'; }
bac=$(sur "sudo crictl pods --name trois-conteneurs -q" | head -1)
echo "nœud : $noeud"
echo "bac à sable du pod (crictl pods) : ${bac:0:12}…"
echo "conteneurs de ce bac à sable (crictl ps) :"
sur "sudo crictl ps --pod $bac -o json" | python3 -c '
import json, sys
for c in sorted(json.load(sys.stdin)["containers"], key=lambda c: c["metadata"]["name"]):
    print("  %-10s %s" % (c["metadata"]["name"], c["state"].replace("CONTAINER_", "").lower()))'
echo "le bac à sable est lui-même un conteneur, invisible dans crictl ps :"
sur "sudo ctr -n k8s.io containers info $bac" | python3 -c '
import json, sys
print("  image du bac à sable : " + json.load(sys.stdin)["Image"])'
