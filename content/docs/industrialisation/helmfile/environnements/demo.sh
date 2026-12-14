#!/usr/bin/env bash
# Chapitre V.2.3 : plusieurs environnements, un seul fichier.
#   make labo-complet && ./demo.sh
#
# Le même helmfile (../helmfile.yaml.gotmpl), avec -e recette ou
# -e production :
# 1. ce qui distingue les deux environnements, avant tout déploiement ;
# 2. les deux, installés ;
# 3. helmfile destroy : ce qui part, et ce qui reste.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée les espaces de noms
# boutique-recette et boutique-production, supprimés à la fin. Durée :
# environ 4 minutes.
set -euo pipefail
cd "$(dirname "$0")/.."

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
titre() { printf '\n== %s\n' "$1"; }
efface() {
	for e in recette production; do
		helmfile -e "$e" destroy >/dev/null 2>&1 || true
		kubectl delete namespace "boutique-$e" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	done
	until ! kubectl get namespace boutique-recette >/dev/null 2>&1 &&
		! kubectl get namespace boutique-production >/dev/null 2>&1; do sleep 1; done
}
tmp=$(mktemp -d)
trap 'efface; rm -rf "$tmp"' EXIT
releases() {
	helm list -A -o json | python3 -c '
import json, sys
for r in sorted(json.load(sys.stdin), key=lambda r: (r["namespace"], r["name"])):
    if r["namespace"].startswith("boutique-"):
        print("  %-20s %-9s %-15s révision %s" % (r["namespace"], r["name"], r["chart"], r["revision"]))'
}

efface
titre "1. Ce qui distingue les deux environnements"
for e in recette production; do
	helmfile -e "$e" template --skip-tests 2>/dev/null >"$tmp/$e.yaml"
done
echo "\$ diff <(helmfile -e recette template) <(helmfile -e production template)"
{ diff "$tmp/recette.yaml" "$tmp/production.yaml" || true; } | grep -E '^[<>] ' |
	grep -E 'namespace:|replicas:|LOG_LEVEL|PANNES|memory:|storage:|value: ".*(Recette|Soldes)' |
	sed 's/ *$//' | sort | uniq -c | sed 's/^ *\([0-9]*\) /  (×\1) /'

titre "2. Les deux, installés"
for e in recette production; do
	debut=$(date +%s)
	helmfile -e "$e" apply --suppress-diff >/dev/null 2>&1
	echo "\$ helmfile -e $e apply   ($(($(date +%s) - debut)) s)"
done
releases
for e in recette production; do
	echo "  boutique-$e, copies prêtes : boutique $(kubectl -n "boutique-$e" get deployment boutique -o jsonpath='{.status.readyReplicas}'), vitrine $(kubectl -n "boutique-$e" get deployment vitrine-podinfo -o jsonpath='{.status.readyReplicas}')"
done

titre "3. helmfile -e production destroy"
helmfile -e production destroy 2>&1 | grep -E '^(Deleting|DELETED|release ")' | sed 's/ *$//; s/^/  /' || true
releases
sleep 30   # le temps que les pods s'arrêtent
echo "  l'espace de noms boutique-production : $(kubectl get namespace boutique-production -o jsonpath='{.status.phase}' 2>/dev/null || echo absent)"
echo "  ce qu'il contient encore (hors objets posés par Kubernetes et Istio) :"
kubectl -n boutique-production get all,pvc,secrets,configmaps --no-headers 2>/dev/null | awk '{print $1}' |
	grep -vE 'kube-root-ca|istio-ca' | sed 's/^/    /' || echo "    (rien)"
