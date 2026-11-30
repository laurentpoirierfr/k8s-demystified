#!/usr/bin/env bash
# Chapitre II.2.3 : l'écart entre le fichier et le cluster, et qui le corrige.
#   make labo && ./demo.sh
#
# 1. kubectl diff : ce que changerait apply, avant de l'appliquer.
# 2. La dérive : une modification à la main, vue par diff, effacée par apply.
# 3. Deux boucles : un pod supprimé revient seul ; un Deployment supprimé, non.
#
# Utilise l'espace de noms boutique, supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
MANIFESTE=../manifeste/boutique.yaml
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; k delete namespace boutique --wait=false >/dev/null 2>&1 || true' EXIT
# supprime un espace de noms et attend qu'il ait vraiment disparu
efface() {
	k delete namespace "$@" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	for ns in "$@"; do until ! k get namespace "$ns" >/dev/null 2>&1; do sleep 1; done; done
}
efface boutique
# diff : ne garde que les lignes changées, sans en-têtes
ecart() {
	k diff -f "$1" 2>/dev/null | grep -E '^[-+] ' | grep -vE '^[-+] +(generation|resourceVersion|uid|creationTimestamp):' | sed 's/^/  /' || true
}
copies() { k -n boutique get deployment boutique -o jsonpath='{.spec.replicas} demandées, {.status.readyReplicas} prêtes'; }

k apply -f "$MANIFESTE" >/dev/null
k -n boutique rollout status deployment/boutique --timeout=180s >/dev/null

titre "1. kubectl diff avant apply"
echo "fichier identique au cluster :"
k diff -f "$MANIFESTE" >/dev/null 2>&1 && echo "  aucun écart (code de sortie 0)"
sed 's/^            - name: PGDATABASE$/            - name: LOG_LEVEL\n              value: DEBUG\n            - name: PGDATABASE/' \
	"$MANIFESTE" >"$tmp/boutique.yaml"
echo "fichier modifié (LOG_LEVEL ajouté) :"
ecart "$tmp/boutique.yaml"

titre "2. La dérive"
k -n boutique scale deployment boutique --replicas=5 >/dev/null
k -n boutique rollout status deployment/boutique --timeout=180s >/dev/null
echo "à la main : kubectl scale --replicas=5 → $(copies)"
echo "kubectl diff -f boutique.yaml :"
ecart "$MANIFESTE"
k apply -f "$MANIFESTE" | grep 'deployment.apps/boutique' | sed 's/^/  apply : /'
until [ "$(k -n boutique get pods -l app=boutique --no-headers | wc -l)" -eq 2 ]; do sleep 0.5; done
echo "après apply : $(copies)"

titre "3. Deux boucles"
pod=$(k -n boutique get pods -l app=boutique -o jsonpath='{.items[0].metadata.name}')
k -n boutique delete pod "$pod" --wait=false >/dev/null
sleep 5
echo "pod supprimé : $(copies) 5 s plus tard"
k -n boutique delete deployment boutique >/dev/null
sleep 20
if k -n boutique get deployment boutique >/dev/null 2>&1; then present=présent; else present=absent; fi
echo "Deployment supprimé : 20 s plus tard, il est $present, avec $(k -n boutique get pods -l app=boutique --no-headers 2>/dev/null | wc -l) pod(s)"
k apply -f "$MANIFESTE" | grep 'deployment.apps/boutique' | sed 's/^/  apply : /'
k -n boutique rollout status deployment/boutique --timeout=180s >/dev/null
echo "après apply : $(copies)"
