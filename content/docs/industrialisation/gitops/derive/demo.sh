#!/usr/bin/env bash
# Chapitre V.3.3 : dérive, retour arrière, nettoyage.
#   make labo-complet && ./demo.sh
#
# La recette, déployée par Argo CD depuis le Gitea du labo (comme en V.3.2).
# 1. quelqu'un passe la boutique à 3 copies, à la main ; sans selfHeal ;
# 2. le même, avec selfHeal ;
# 3. un commit casse la boutique (une image qui n'existe pas) : git revert ;
# 4. un commit ajoute une vitrine, un autre la retire : prune.
#
# Labo complet par défaut (KUBECONFIG_LABO). Crée le dépôt, l'Application et
# l'espace de noms boutique-recette, supprimés à la fin. Durée : environ
# 5 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap nettoie EXIT
copies() { kubectl -n "$NS" get deployment boutique -o jsonpath='{.spec.replicas}'; }
pousse() {   # pousse, prévient Argo CD, et attend qu'il ait relu ce commit
	git_ push -q origin main 2>&1 | grep -v '^remote:' || true
	rafraichit
	until [ "$(kubectl -n argocd get application boutique-recette -o jsonpath='{.status.sync.revision}')" = "$(git_ rev-parse HEAD)" ]; do sleep 1; done
}

nettoie_cluster
depot_neuf
identifiants
kubectl apply -f ../application.yaml >/dev/null
attend "$(git_ rev-parse HEAD)"
echo "boutique-recette : $(etat)"

titre "1. La boutique passe à 3 copies, à la main (selfHeal: false)"
kubectl -n "$NS" scale deployment boutique --replicas=3 >/dev/null
sleep 5; rafraichit; sleep 10
echo "  copies demandées : $(copies) ; boutique-recette : $(etat)"
kubectl -n argocd get application boutique-recette -o jsonpath='{range .status.resources[?(@.status=="OutOfSync")]}  hors de git : {.kind} {.name}{"\n"}{end}'

titre "2. Le même, avec selfHeal"
debut=$(date +%s)
kubectl -n argocd patch application boutique-recette --type=merge \
	-p '{"spec":{"syncPolicy":{"automated":{"selfHeal":true}}}}' >/dev/null
until [ "$(copies)" = 1 ]; do sleep 1; done
echo "  selfHeal activé : copies ramenées à $(copies) en $(($(date +%s) - debut)) s"
kubectl -n "$NS" scale deployment boutique --replicas=3 >/dev/null
debut=$(date +%s)
until [ "$(copies)" = 1 ]; do sleep 1; done
echo "  à la main, encore : corrigée en $(($(date +%s) - debut)) s ; $(etat)"

titre "3. Un commit casse la boutique ; git revert"
cat >>"$tmp/depot/overlays/recette/kustomization.yaml" <<'YAML'
images:
  - name: ghcr.io/laurentpoirierfr/boutique
    newTag: 9.9.9                 # cette version n'existe pas
YAML
git_ commit -q -am "Recette : boutique 9.9.9"
pousse
sleep 30
echo "  après « $(git_ log -1 --format=%s) » : $(etat)"
kubectl -n "$NS" get pods -l app=boutique --no-headers | awk '{print "  " $1, $3}'
git_ revert --no-edit HEAD >/dev/null
echo "\$ git revert HEAD ; git push"
debut=$(date +%s)
pousse
attend "$(git_ rev-parse HEAD)"
echo "  après « $(git_ log -1 --format=%s) » :"
echo "    $(etat) ; $(($(date +%s) - debut)) s"
git_ log --oneline | sed 's/^/  /'

titre "4. Une vitrine ajoutée, puis retirée"
cp vitrine.yaml "$tmp/depot/overlays/recette/"
sed -i 's/^  - espace.yaml$/  - espace.yaml\n  - vitrine.yaml/' "$tmp/depot/overlays/recette/kustomization.yaml"
git_ add -A; git_ commit -q -m "Recette : une vitrine"
pousse
attend "$(git_ rev-parse HEAD)"
echo "  après « $(git_ log -1 --format=%s) » : $(kubectl -n "$NS" get deployments --no-headers | awk '{printf "%s ", $1}' | sed 's/ *$//')"
git_ rm -q overlays/recette/vitrine.yaml
sed -i '/^  - vitrine.yaml$/d' "$tmp/depot/overlays/recette/kustomization.yaml"
git_ commit -q -am "Recette : plus de vitrine"
pousse
attend "$(git_ rev-parse HEAD)"
sleep 5
echo "  après « $(git_ log -1 --format=%s) » : $(kubectl -n "$NS" get deployments --no-headers | awk '{printf "%s ", $1}' | sed 's/ *$//')"
