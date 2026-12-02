#!/usr/bin/env bash
# Chapitre II.3.3 : pourquoi on ne crée presque jamais un pod à la main.
#   make labo && ./demo.sh
#
# 1. Un pod ne se modifie presque pas : la plupart des champs sont figés.
# 2. Un pod nu supprimé est perdu ; celui d'un Deployment est remplacé, par un
#    autre pod, avec un autre nom et une autre adresse.
#
# Crée l'espace de noms demo-main, supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NS=demo-main
IMAGE=ghcr.io/laurentpoirierfr/boutique:0.1.0
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
efface
k create namespace "$NS" >/dev/null
k -n "$NS" run nu --image="$IMAGE" --env=PGHOST=127.0.0.1 >/dev/null
k -n "$NS" create deployment geree --image="$IMAGE" --replicas=1 >/dev/null
k -n "$NS" wait --for=condition=Ready pod/nu --timeout=120s >/dev/null 2>&1 ||
	k -n "$NS" wait --for=jsonpath='{.status.phase}'=Running pod/nu --timeout=60s >/dev/null
k -n "$NS" rollout status deployment/geree --timeout=120s >/dev/null

titre "1. Modifier un pod"
echo "\$ kubectl set env pod/nu LOG_LEVEL=DEBUG"
k -n "$NS" set env pod/nu LOG_LEVEL=DEBUG 2>&1 | grep -oE 'spec: Forbidden: pod updates may not change fields other than' |
	sed 's/^/  refusé : /' || true
echo "\$ kubectl label pod/nu equipe=boutique"
k -n "$NS" label pod/nu equipe=boutique 2>&1 | sed 's/^/  /'
echo "\$ kubectl set image pod/nu nu=…/boutique:0.1.0   (même image : accepté)"
sortie=$(k -n "$NS" set image pod/nu nu="$IMAGE" 2>&1 || true)
echo "  ${sortie:-(aucune sortie : aucun changement)}"

titre "2. Supprimer un pod"
k -n "$NS" delete pod nu --wait=true >/dev/null
echo "pod nu supprimé ; 10 s plus tard :"
sleep 10
{ k -n "$NS" get pod nu 2>&1 || true; } | grep -oE 'pods "nu" not found' | sed 's/^/  /'
avant=$(k -n "$NS" get pods -l app=geree -o jsonpath='{.items[0].metadata.name} {.items[0].status.podIP}')
k -n "$NS" delete pod "${avant%% *}" --wait=false >/dev/null
k -n "$NS" rollout status deployment/geree --timeout=120s >/dev/null
until [ "$(k -n "$NS" get pods -l app=geree --no-headers | wc -l)" -eq 1 ]; do sleep 0.5; done
apres=$(k -n "$NS" get pods -l app=geree -o jsonpath='{.items[0].metadata.name} {.items[0].status.podIP}')
echo "pod du Deployment geree supprimé :"
echo "  avant : ${avant% *}   ${avant#* }"
echo "  après : ${apres% *}   ${apres#* }"
