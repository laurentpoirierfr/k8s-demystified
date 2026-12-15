#!/usr/bin/env bash
# Chapitre V.7.1 : Flux, des contrôleurs et des ressources.
#   make labo-complet && ./demo.sh
#
# 1. Flux dans le labo (../flux.sh) : ses contrôleurs, ses ressources.
# 2. Une source (../source.yaml) et une Kustomization (../recette.yaml) : la
#    recette Kustomize du chapitre V.1, depuis le Gitea du labo.
# 3. Un commit change la recette : sans rien faire, puis en prévenant Flux.
# 4. Une dérive à la main.
#
# Labo complet par défaut (KUBECONFIG_LABO). Installe Flux s'il manque, et
# le laisse. Crée un dépôt Gitea, les objets de Flux et l'espace de noms
# boutique-recette, supprimés à la fin. Durée : environ 6 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap nettoie EXIT
copies() { kubectl -n "$NS" get deploy boutique -o jsonpath='{.spec.replicas}'; }

../flux.sh
nettoie_cluster

titre "1. Flux dans le labo"
kubectl -n flux-system get deployments --no-headers \
	-o custom-columns=N:.metadata.name,I:.spec.template.spec.containers[0].image |
	awk '{sub(/.*\//, "", $2); printf "  %-28s %s\n", $1, $2}'
echo "  ressources de Flux : $(kubectl api-resources --no-headers | grep -c 'toolkit.fluxcd.io'), dont :"
echo "    $(kubectl api-resources --no-headers | grep 'toolkit.fluxcd.io' | awk '{print $NF}' |
		grep -E '^(GitRepository|OCIRepository|Kustomization|HelmRelease)$' | sort | paste -sd, | sed 's/,/, /g')"

titre "2. Une source et une Kustomization"
depot_neuf
identifiants
commit=$(git_ rev-parse HEAD)
debut=$(date +%s)
kubectl apply -f ../source.yaml -f ../recette.yaml >/dev/null
attend gitrepository boutique "$commit"
echo "  GitRepository : $(etat gitrepository boutique) ; $(($(date +%s) - debut)) s"
attend kustomization boutique-recette "$commit"
echo "  Kustomization : $(etat kustomization boutique-recette) ; $(($(date +%s) - debut)) s"
kubectl -n "$NS" get deployments --no-headers | awk '{print "  " $1, $2}'

titre "3. Un commit change la recette"
python3 - "$tmp/depot/kustomize/overlays/recette/kustomization.yaml" <<'PY'
import sys
p = sys.argv[1]; s = open(p, encoding="utf-8").read()
s += "replicas:\n  - name: boutique\n    count: 2\n"
open(p, "w", encoding="utf-8").write(s)
PY
git_ commit -q -am "Recette : deux copies"
pousse
commit=$(git_ rev-parse HEAD)
debut=$(date +%s)
attend kustomization boutique-recette "$commit"
echo "  sans rien faire : appliqué $(($(date +%s) - debut)) s après le push (copies : $(copies))"
sed -i 's/count: 2/count: 1/' "$tmp/depot/kustomize/overlays/recette/kustomization.yaml"
git_ commit -q -am "Recette : une copie"
pousse
commit=$(git_ rev-parse HEAD)
debut=$(date +%s)
reconcilie gitrepository boutique   # ce que ferait un webhook de Gitea
attend gitrepository boutique "$commit"
reconcilie kustomization boutique-recette
attend kustomization boutique-recette "$commit"
echo "  Flux prévenu : appliqué $(($(date +%s) - debut)) s après le push (copies : $(copies))"

titre "4. Une dérive à la main"
echo "\$ kubectl -n $NS scale deployment boutique --replicas=3"
kubectl -n "$NS" scale deployment boutique --replicas=3 >/dev/null
debut=$(date +%s)
until [ "$(copies)" = 1 ]; do sleep 1; done
echo "  remise à 1 copie $(($(date +%s) - debut)) s plus tard, à la réconciliation suivante"
