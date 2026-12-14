#!/usr/bin/env bash
# Chapitre V.1.2 : Helm, un chart pour la boutique.
#   make labo-complet && ./demo.sh
#
# Le chart boutique/ et ses valeurs par environnement (values-*.yaml).
# 1. Ce que le chart produit, avant tout déploiement (helm template).
# 2. L'installation de la recette (helm install).
# 3. Une valeur change (helm upgrade), puis on revient (helm rollback).
# 4. Où Helm range ses releases.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée l'espace de noms
# boutique-recette, supprimé à la fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
NS=boutique-recette
titre() { printf '\n== %s\n' "$1"; }
efface() {
	helm uninstall boutique -n "$NS" >/dev/null 2>&1 || true
	kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! kubectl get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
montre() {
	local n=$1; shift
	echo "\$ $*" | fold -s -w 74 | sed -e '$!s/ *$/ \\/' -e '2,$s/^/    /'
	{ bash -c "$*" 2>&1 || true; } | fold -s -w 80 | head -"$n" | sed 's/ *$//' || true
}
pods() {
	kubectl -n "$NS" get pods -l app.kubernetes.io/name=boutique --no-headers \
		-o custom-columns=POD:.metadata.name,AGE:.metadata.creationTimestamp | sed 's/^/  /'
}
# helm list et helm history, en JSON, réduits aux colonnes utiles
liste() {
	echo "\$ helm list -n boutique-recette -o json   (colonnes choisies)"
	helm list -n "$NS" -o json | python3 -c '
import json, sys
print("  %-9s %-9s %-15s %s" % ("NAME", "REVISION", "CHART", "APP VERSION"))
for r in json.load(sys.stdin):
    print("  %-9s %-9s %-15s %s" % (r["name"], r["revision"], r["chart"], r["app_version"]))'
}
historique() {
	echo "\$ helm history boutique -n boutique-recette -o json   (colonnes choisies)"
	helm history boutique -n "$NS" -o json | python3 -c '
import json, sys
print("  %-9s %-11s %s" % ("REVISION", "STATUS", "DESCRIPTION"))
for r in json.load(sys.stdin):
    print("  %-9s %-11s %s" % (r["revision"], r["status"], r["description"]))'
}
journal() {   # le niveau de journal que voit la boutique
	echo "  LOG_LEVEL : $(kubectl -n "$NS" get configmap boutique-config -o jsonpath='{.data.LOG_LEVEL}')"
}

efface
titre "1. Ce que le chart produit (helm template)"
montre 3 helm lint boutique -f values-recette.yaml
montre 12 helm template boutique boutique -f values-recette.yaml \| grep "'^kind:'" \| sort \| uniq -c
montre 6 helm template boutique boutique -f values-production.yaml \
	\| grep -E "'replicas:|image: ghcr|memory'"

titre "2. La recette, installée"
montre 8 helm install boutique boutique -n boutique-recette --create-namespace \
	-f values-recette.yaml --wait --timeout 5m
liste
journal
pods

titre "3. Une valeur change, puis on revient"
montre 3 helm upgrade boutique boutique -n boutique-recette -f values-recette.yaml \
	--set logLevel=WARN --wait \| head -1
kubectl -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
journal
pods
montre 3 helm rollback boutique 1 -n boutique-recette --wait
kubectl -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
until [ "$(kubectl -n "$NS" get pods -l app.kubernetes.io/name=boutique --no-headers | wc -l)" = 1 ]; do sleep 1; done
journal
historique

titre "4. Où Helm range ses releases"
montre 5 kubectl -n boutique-recette get secrets -l owner=helm
montre 3 kubectl -n boutique-recette get secret sh.helm.release.v1.boutique.v3 \
	-o jsonpath="'{.data.release}'" \| base64 -d \| base64 -d \| gunzip \| wc -c
