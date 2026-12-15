#!/usr/bin/env bash
# Chapitre V.6.2 : un dépôt, deux environnements, et la dérive corrigée.
#   make labo-complet && labo/argocd-helmfile.sh installe && ./demo.sh
#
# 1. Deux Applications, recette et production, sur le même helmfile
#    (../application.yaml, ../application-production.yaml).
# 2. Un commit ne change que les valeurs de la recette.
# 3. Une dérive à la main dans la recette : selfHeal la corrige, ce que
#    helmfile apply ne faisait pas (chapitre V.2.2).
#
# Labo complet par défaut (KUBECONFIG_LABO), plugin installé. Crée un dépôt
# Gitea, deux Applications et leurs espaces de noms, supprimés à la fin.
# Durée : environ 4 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap nettoie EXIT
copies() {   # copies ENVIRONNEMENT : les copies voulues de chaque Deployment
	kubectl -n "boutique-$1" get deployments --no-headers \
		-o custom-columns=N:.metadata.name,C:.spec.replicas | awk '{printf "%s %s, ", $1, $2}' | sed 's/, $//'
}

kubectl -n argocd get deploy argocd-repo-server -o jsonpath='{.spec.template.spec.containers[*].name}' |
	grep -qw helmfile || "$RACINE/labo/argocd-helmfile.sh" installe >/dev/null
nettoie_cluster
depot_neuf
identifiants

titre "1. Deux Applications sur le même helmfile"
diff ../application.yaml ../application-production.yaml | grep '^[<>]' | grep -v '^. #' | sed 's/^/  /' || true
debut=$(date +%s)
kubectl apply -f ../application.yaml -f ../application-production.yaml >/dev/null
commit=$(git_ rev-parse HEAD)
attend boutique-recette "$commit"; attend boutique-production "$commit"
echo "  synchronisées et saines $(($(date +%s) - debut)) s après leur création"
for e in recette production; do echo "  $e : $(copies $e)"; done

titre "2. Un commit ne change que la recette"
sed -i 's/copies: 1/copies: 2/' "$tmp/depot/helmfile/environnements/recette.yaml"
git_ commit -q -am "Recette : deux copies de la vitrine"
echo "\$ git show --stat HEAD"
git_ show --stat --format='  %h %s' HEAD | sed '/^$/d; s/^ \([^ ]\)/  \1/'
pousse
commit=$(git_ rev-parse HEAD)
debut=$(date +%s)
rafraichit boutique-recette; rafraichit boutique-production
attend boutique-recette "$commit"; attend boutique-production "$commit"
echo "  les deux Applications sur $(echo "$commit" | cut -c1-7), $(($(date +%s) - debut)) s après le push"
kubectl -n boutique-recette rollout status deployment/vitrine-podinfo --timeout=300s >/dev/null
for e in recette production; do echo "  $e : $(copies $e)"; done
for e in recette production; do
	kubectl -n argocd get application "boutique-$e" \
		-o jsonpath="  $e : dernière synchronisation sur {.status.operationState.syncResult.revision}{'\n'}" |
		sed -E 's/([0-9a-f]{7})[0-9a-f]{33}/\1/'
done

titre "3. Une dérive à la main, dans la recette"
echo "\$ kubectl -n boutique-recette scale deployment vitrine-podinfo --replicas=5"
kubectl -n boutique-recette scale deployment vitrine-podinfo --replicas=5 >/dev/null
debut=$(date +%s)
until [ "$(kubectl -n boutique-recette get deploy vitrine-podinfo -o jsonpath='{.spec.replicas}')" = 2 ]; do sleep 1; done
echo "  remise à 2 copies par selfHeal, $(($(date +%s) - debut)) s plus tard"
kubectl -n argocd get application boutique-recette \
	-o jsonpath='  dernière opération : {.status.operationState.operation.initiatedBy.automated}, {.status.operationState.message}{"\n"}' |
	sed 's/: true,/: automatique,/'
