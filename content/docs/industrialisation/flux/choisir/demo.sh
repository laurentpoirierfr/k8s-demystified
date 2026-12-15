#!/usr/bin/env bash
# Chapitre V.7.3 : suspendre, reprendre, et ce que coûtent Argo CD et Flux.
#   make labo-complet && ./demo.sh
#
# 1. Suspendre Flux sur la recette, le temps d'une intervention à la main.
# 2. Reprendre : la dérive est corrigée.
# 3. Argo CD et Flux, côte à côte dans le labo : pods et mémoire.
#
# Labo complet par défaut (KUBECONFIG_LABO). Installe Flux s'il manque. Crée
# un dépôt Gitea, les objets de Flux et l'espace de noms boutique-recette,
# supprimés à la fin. Durée : environ 4 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap nettoie EXIT
copies() { kubectl -n "$NS" get deploy boutique -o jsonpath='{.spec.replicas}'; }
suspend() {   # suspend true|false : ce que font `flux suspend` et `flux resume`
	kubectl -n flux-system patch kustomization boutique-recette --type merge \
		-p "{\"spec\":{\"suspend\":$1}}" >/dev/null
}

../flux.sh >/dev/null
nettoie_cluster
depot_neuf
identifiants
kubectl apply -f ../source.yaml -f ../recette.yaml >/dev/null
attend kustomization boutique-recette "$(git_ rev-parse HEAD)"
echo "boutique-recette : $(etat kustomization boutique-recette)"

titre "1. Suspendre Flux sur la recette"
suspend true
kubectl -n flux-system get kustomization boutique-recette \
	-o jsonpath='  spec.suspend : {.spec.suspend}{"\n"}'
echo "\$ kubectl -n $NS scale deployment boutique --replicas=3"
kubectl -n "$NS" scale deployment boutique --replicas=3 >/dev/null
sleep 90
echo "  90 s plus tard (intervalle : 1 min) : $(copies) copies"

titre "2. Reprendre"
debut=$(date +%s)
suspend false
until [ "$(copies)" = 1 ]; do sleep 1; done
echo "  remise à 1 copie $(($(date +%s) - debut)) s après la reprise"

titre "3. Argo CD et Flux, côte à côte"
for ns in argocd flux-system; do
	kubectl -n "$ns" get pods --no-headers | wc -l | sed "s/^/  $ns : pods /" | tr -d '\n'
	kubectl top pods -n "$ns" --no-headers 2>/dev/null |
		awk '{m += $3 + 0} END {printf ", mémoire utilisée %d Mi\n", m}'
done
echo "  objets suivis : $(kubectl -n argocd get applications --no-headers 2>/dev/null | wc -l) Application d'Argo CD," \
	"$(kubectl -n flux-system get kustomizations,helmreleases --no-headers 2>/dev/null | wc -l) objet de Flux"
