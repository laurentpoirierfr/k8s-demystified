#!/usr/bin/env bash
# Chapitre V.6.3 : ce que l'on perd, et ce que l'on gagne.
#   make labo-complet && labo/argocd-helmfile.sh installe && ./demo.sh
#
# 1. needs : la vitrine attendait la boutique (V.2.1) ; et maintenant ?
# 2. Un commit casse le helmfile : que fait Argo CD ?
# 3. Revenir en arrière : plus de helm rollback, mais git revert.
#
# Labo complet par défaut (KUBECONFIG_LABO), plugin installé. Crée un dépôt
# Gitea, une Application et l'espace de noms boutique-recette, supprimés à
# la fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap nettoie EXIT

kubectl -n argocd get deploy argocd-repo-server -o jsonpath='{.spec.template.spec.containers[*].name}' |
	grep -qw helmfile || "$RACINE/labo/argocd-helmfile.sh" installe >/dev/null
nettoie_cluster
depot_neuf
identifiants
kubectl apply -f ../application.yaml >/dev/null
attend boutique-recette "$(git_ rev-parse HEAD)"
echo "boutique-recette : $(etat boutique-recette)"

titre "1. needs : la vitrine attendait la boutique"
kubectl -n argocd get application boutique-recette -o json | python3 -c '
import json, sys
r = json.load(sys.stdin)["status"]["resources"]
print("  %d objets suivis par l’Application, sans annotation sync-wave :" % len(r))
print("  une seule vague, appliquée d’un coup")'
for d in boutique vitrine-podinfo; do
	kubectl -n boutique-recette get deploy "$d" -o jsonpath='{.metadata.name} {.metadata.creationTimestamp}{"\n"}'
done | awk '{printf "  %-16s créé à %s\n", $1, substr($2, 12, 8)}'
pret=$(kubectl -n boutique-recette get deploy boutique \
	-o jsonpath='{.status.conditions[?(@.type=="Available")].lastTransitionTime}')
echo "  boutique prête à $(echo "$pret" | cut -c12-19)"

titre "2. Un commit casse le helmfile"
sed -i 's/{{ .Values.vitrine.copies }}/{{ .Values.vitrine.copie }}/' "$tmp/depot/helmfile/helmfile.yaml.gotmpl"
git_ commit -q -am "Vitrine : une faute de frappe"
pousse
casse=$(git_ rev-parse HEAD)
rafraichit boutique-recette
until kubectl -n argocd get application boutique-recette \
	-o jsonpath='{.status.conditions[*].type}' | grep -q ComparisonError; do sleep 1; done
echo "  boutique-recette : $(etat boutique-recette)"
kubectl -n argocd get application boutique-recette -o jsonpath='{.status.conditions[0].message}' |
	grep -o 'map has no entry for key "[^"]*"' | head -1 | sed 's/^/  ComparisonError : … /'
kubectl -n boutique-recette get deployments --no-headers | awk '{print "  " $1, $2}'

titre "3. Revenir en arrière : git revert"
montre_hist() {
	kubectl -n argocd get application boutique-recette -o json | python3 -c '
import json, sys
for h in json.load(sys.stdin)["status"].get("history", []):
    print("  #%s  révision %s  %s" % (h["id"], h["revision"][:7], h["deployedAt"][11:19]))'
}
echo "  historique des synchronisations (helm rollback n'a rien à défaire) :"
montre_hist
git_ revert --no-edit HEAD >/dev/null
pousse
commit=$(git_ rev-parse HEAD)
rafraichit boutique-recette
attend boutique-recette "$commit"
echo "\$ git log --oneline"
git_ log --oneline | sed 's/^/  /'
echo "  boutique-recette : $(etat boutique-recette)"
echo "  le commit cassé ($(echo "$casse" | cut -c1-7)) n'a jamais été appliqué :"
montre_hist
