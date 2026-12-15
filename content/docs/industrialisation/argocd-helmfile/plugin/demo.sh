#!/usr/bin/env bash
# Chapitre V.6.1 : Argo CD lit un helmfile, par un plugin.
#   make labo-complet && labo/argocd-helmfile.sh installe && ./demo.sh
#
# 1. Le plugin, dans le repo-server (annexe F).
# 2. Le dépôt : le helmfile du chapitre V.2 et le chart du chapitre V.1.
# 3. L'Application (../application.yaml), et sa première synchronisation.
# 4. Ce qui tourne, et ce que Helm en sait.
#
# Labo complet par défaut (KUBECONFIG_LABO), plugin installé (le script
# l'installe s'il manque). Crée un dépôt Gitea, une Application et l'espace
# de noms boutique-recette, supprimés à la fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap nettoie EXIT
montre() {
	local n=$1; shift
	echo "\$ $*" | fold -s -w 74 | sed -e '$!s/ *$/ \\/' -e '2,$s/^/    /'
	{ bash -c "$*" 2>&1 || true; } | fold -s -w 80 | head -"$n" | sed 's/ *$//' || true
}

kubectl -n argocd get deploy argocd-repo-server -o jsonpath='{.spec.template.spec.containers[*].name}' |
	grep -qw helmfile || "$RACINE/labo/argocd-helmfile.sh" installe >/dev/null
nettoie_cluster

titre "1. Le plugin, dans le repo-server"
montre 3 kubectl -n argocd get deploy argocd-repo-server -o \
	jsonpath="'{range .spec.template.spec.containers[*]}{.name} {.image}{\"\\n\"}{end}'" \
	\| sed -E "'s/@sha256:(.{12}).*/@sha256:\\1…/'"
pod=$(kubectl -n argocd get pods -l app.kubernetes.io/name=argocd-repo-server \
	--sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1:].metadata.name}')
{ kubectl -n argocd logs "$pod" -c helmfile || true; } | grep serving | head -1 |
	python3 -c 'import json, sys; print("  journal du conteneur helmfile :\n   ", json.load(sys.stdin)["msg"].replace("/home/argocd/cmp-server", "…"))'

titre "2. Le dépôt : le helmfile et son chart"
depot_neuf
echo "\$ find . -type f | sort"
(cd "$tmp/depot" && find . -path ./.git -prune -o -type f -print | sort | sed 's|^\./|  |')

titre "3. L'Application, et sa première synchronisation"
identifiants
debut=$(date +%s)
kubectl apply -f ../application.yaml >/dev/null
attend boutique-recette "$(git_ rev-parse HEAD)"
echo "  boutique-recette : $(etat boutique-recette) ; $(($(date +%s) - debut)) s après sa création"
kubectl -n argocd get application boutique-recette \
	-o jsonpath='  type de source : {.status.sourceType} ; {.status.operationState.message}{"\n"}'

titre "4. Ce qui tourne, et ce que Helm en sait"
montre 4 kubectl -n boutique-recette get deployments
montre 3 kubectl -n boutique-recette get deploy vitrine-podinfo -o \
	jsonpath="'{.metadata.labels.app\\.kubernetes\\.io/managed-by}{\"\\n\"}'"
montre 3 helm list -n boutique-recette
montre 3 kubectl -n boutique-recette get secrets -l owner=helm
