#!/usr/bin/env bash
# Chapitre V.1.1 : Kustomize, une base et ses déclinaisons.
#   make labo-complet && ./demo.sh
#
# Une base (base/) et deux déclinaisons (overlays/recette, overlays/production).
# 1. Ce que chaque déclinaison produit, et ce qui les distingue.
# 2. La recette, appliquée au cluster.
# 3. Une valeur de configuration change : que devient la boutique ?
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée l'espace de noms
# boutique-recette, supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
NS=boutique-recette
titre() { printf '\n== %s\n' "$1"; }
efface() {
	kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! kubectl get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
tmp=$(mktemp -d)
trap 'efface; rm -rf "$tmp"' EXIT
montre() {
	local n=$1; shift
	echo "\$ $*" | sed "s|$tmp|\$tmp|g" | fold -s -w 74 | sed -e '$!s/ *$/ \\/' -e '2,$s/^/    /'
	{ bash -c "$*" 2>&1 || true; } | fold -s -w 80 | head -"$n" | sed 's/ *$//' || true
}
pods() {
	kubectl -n "$NS" get pods -l app=boutique --no-headers \
		-o custom-columns=POD:.metadata.name,CONFIG:.spec.containers[0].envFrom[0].configMapRef.name | sed 's/^/  /'
}

efface
titre "1. Ce que produit chaque déclinaison"
montre 10 kubectl kustomize overlays/recette \| grep "'^kind:'" \| sort \| uniq -c
for d in recette production; do kubectl kustomize overlays/$d >"$tmp/$d.yaml"; done
echo "ce qui distingue la production de la recette :"
{ diff "$tmp/recette.yaml" "$tmp/production.yaml" || true; } | grep -E '^[<>] ' |
	grep -E 'namespace:|replicas:|image:.*boutique|memory|LOG_LEVEL|PANNES|environnement:|boutique-config-' |
	sort -u | sed 's/^/  /; s/ *$//' | head -20 || true

titre "2. La recette, appliquée"
montre 12 kubectl apply -k overlays/recette
kubectl -n "$NS" rollout status deployment --timeout=300s >/dev/null
montre 4 kubectl -n boutique-recette get configmaps -l app.kubernetes.io/part-of=boutique
pods

titre "3. LOG_LEVEL passe à WARN dans la recette"
cp -r . "$tmp/k"
sed -i 's/      - LOG_LEVEL=DEBUG/      - LOG_LEVEL=WARN/' "$tmp/k/overlays/recette/kustomization.yaml"
montre 12 kubectl apply -k "$tmp/k/overlays/recette" \| grep -E "'configmap|deployment.apps/boutique'"
kubectl -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
until [ "$(kubectl -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 1 ]; do sleep 1; done
montre 4 kubectl -n boutique-recette get configmaps -l app.kubernetes.io/part-of=boutique
pods
