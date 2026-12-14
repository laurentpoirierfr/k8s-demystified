#!/usr/bin/env bash
# Chapitre V.2.2 : voir avant de changer.
#   make labo-complet && ./demo.sh
#
# La recette est installée par helmfile (../helmfile.yaml.gotmpl). Puis :
# 1. le bandeau de la vitrine change dans le fichier : helmfile diff ;
# 2. helmfile apply ;
# 3. quelqu'un passe la vitrine à 3 copies, à la main : que voit helmfile
#    diff ? Et avec --three-way-merge ?
# Les modifications se font dans une copie (dossier temporaire).
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée l'espace de noms
# boutique-recette, supprimé à la fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")/.."

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
NS=boutique-recette
tmp=$(mktemp -d)
titre() { printf '\n== %s\n' "$1"; }
efface() {
	(cd "$tmp/helmfile" 2>/dev/null && helmfile -e recette destroy >/dev/null 2>&1) || true
	kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! kubectl get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap 'efface; rm -rf "$tmp"' EXIT
# le diff, réduit à ses lignes changées, et son code de sortie
diff_() {
	local code=0
	helmfile -e recette diff --detailed-exitcode "$@" >"$tmp/diff" 2>&1 || code=$?
	grep -E '^(boutique-recette, |[-+]  )' "$tmp/diff" | sed 's/ *$//; s/^/  /' || echo "  (aucune différence)"
	echo "  code de sortie : $code"
}
copies() { echo "  copies de la vitrine : $(kubectl -n "$NS" get deployment vitrine-podinfo -o jsonpath='{.spec.replicas}')"; }

# une copie des fichiers, pour les modifier sans toucher au dépôt
mkdir -p "$tmp/helm-kustomize"
cp -r . "$tmp/helmfile"
cp -r ../helm-kustomize/helm "$tmp/helm-kustomize/"
cd "$tmp/helmfile"
efface
helmfile -e recette apply --suppress-diff >/dev/null 2>&1

titre "1. Le bandeau change dans le fichier"
sed -i 's/bandeau: .*/bandeau: "Recette : la caisse est ouverte"/' environnements/recette.yaml
echo "\$ helmfile -e recette diff --detailed-exitcode"
diff_

titre "2. helmfile apply"
echo "\$ helmfile -e recette apply"
helmfile -e recette apply 2>&1 | grep -E '^(Upgrading|Comparing)' | sed -E 's/release=([a-z]+),.*/release=\1/; s/^/  /'
echo "\$ helmfile -e recette diff --detailed-exitcode"
diff_

titre "3. La vitrine passe à 3 copies, à la main"
kubectl -n "$NS" scale deployment vitrine-podinfo --replicas=3 >/dev/null
copies
echo "\$ helmfile -e recette diff --detailed-exitcode"
diff_
echo "\$ helmfile -e recette diff --detailed-exitcode --diff-args --three-way-merge"
diff_ --diff-args --three-way-merge
echo "\$ helmfile -e recette apply --diff-args --three-way-merge"
helmfile -e recette apply --diff-args --three-way-merge 2>&1 |
	grep -E '^Upgrading' | sed -E 's/release=([a-z]+),.*/release=\1/; s/^/  /' || true
sleep 10
copies
echo "  révision de la vitrine : $(helm list -n "$NS" -o json | python3 -c '
import json, sys
print([r["revision"] for r in json.load(sys.stdin) if r["name"] == "vitrine"][0])')"
