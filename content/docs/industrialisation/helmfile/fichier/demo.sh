#!/usr/bin/env bash
# Chapitre V.2.1 : un environnement en un fichier.
#   make labo-complet && ./demo.sh
#
# Le helmfile (../helmfile.yaml.gotmpl) décrit la recette : la boutique et
# sa vitrine (podinfo). Puis :
# 1. ce qu'il déclare, et ce qu'il produit ;
# 2. helmfile apply, une première fois ;
# 3. helmfile apply, une seconde fois, sans rien changer ;
# 4. le résultat, dans le cluster.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée l'espace de noms
# boutique-recette, supprimé à la fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")/.."

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
NS=boutique-recette
titre() { printf '\n== %s\n' "$1"; }
efface() {
	helmfile -e recette destroy >/dev/null 2>&1 || true
	kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! kubectl get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
montre() {
	local n=$1; shift
	echo "\$ $*" | fold -s -w 74 | sed -e '$!s/ *$/ \\/' -e '2,$s/^/    /'
	{ bash -c "$*" 2>&1 || true; } | fold -s -w 80 | head -"$n" | sed 's/ *$//' || true
}
# ce que helmfile a fait, sans le détail de chaque objet
resume() {
	grep -E '^(Upgrading|Comparing|NAME  |boutique  |vitrine  )' |
		sed -E 's/^(Comparing|Upgrading) release=([a-z]+),.*/  \1 release=\2/' |
		awk '/^(NAME|boutique|vitrine) / {printf "  %-10s %-8s %s\n", $1, $(NF-1), $NF; next} {print}' || true
}

efface
titre "1. Ce qu'il déclare, et ce qu'il produit"
echo "\$ helmfile -e recette list --output json   (colonnes choisies)"
helmfile -e recette list --output json 2>/dev/null | python3 -c '
import json, sys
for r in json.load(sys.stdin):
    print("  %-9s %-17s %-42s %s" % (r["name"], r["namespace"], r["chart"], r["version"] or "(local)"))'
montre 10 helmfile -e recette template --skip-tests 2\>/dev/null \| grep "'^kind:'" \| sort \| uniq -c

titre "2. helmfile apply, une première fois"
debut=$(date +%s)
echo "\$ helmfile -e recette apply"
helmfile -e recette apply --suppress-diff 2>&1 | resume
echo "  ($(($(date +%s) - debut)) s)"

titre "3. helmfile apply, une seconde fois, sans rien changer"
debut=$(date +%s)
echo "\$ helmfile -e recette apply"
helmfile -e recette apply 2>&1 | resume
echo "  ($(($(date +%s) - debut)) s)"

titre "4. Dans le cluster"
echo "\$ helm list -n boutique-recette -o json   (colonnes choisies)"
helm list -n "$NS" -o json | python3 -c '
import json, sys
for r in json.load(sys.stdin):
    print("  %-9s révision %-3s %-16s %s" % (r["name"], r["revision"], r["chart"], r["status"]))'
kubectl -n "$NS" run client --image=docker.io/curlimages/curl:8.17.0 -- sleep infinity >/dev/null
kubectl -n "$NS" wait --for=condition=Ready pod/client --timeout=120s >/dev/null
echo "la vitrine affiche : $(kubectl -n "$NS" exec client -- curl -s http://vitrine-podinfo:9898/ |
	sed -nE 's/.*"message": "([^"]*)".*/\1/p')"
echo "la boutique répond : $(kubectl -n "$NS" exec client -- curl -s http://boutique/ |
	sed -E 's/.*"version":"([^"]+)".*/version \1/')"
