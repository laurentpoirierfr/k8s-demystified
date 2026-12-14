#!/usr/bin/env bash
# Chapitre V.3.2 : Argo CD, le dépôt décrit, le cluster suit.
#   make labo-complet && ./demo.sh
#
# Un dépôt de déploiement dans le Gitea du labo (la recette Kustomize du
# chapitre V.1), et une Application Argo CD qui le suit (../application.yaml).
# 1. le dépôt ;
# 2. l'Application, et la première synchronisation ;
# 3. un commit change la recette, et Argo CD est prévenu (comme par un
#    webhook) : combien de temps ;
# 4. un autre commit, sans le prévenir : combien de temps.
#
# Labo complet par défaut (KUBECONFIG_LABO). Crée le dépôt, l'Application et
# l'espace de noms boutique-recette, supprimés à la fin. Durée : environ
# 8 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap nettoie EXIT

nettoie_cluster

titre "1. Le dépôt de déploiement, dans Gitea"
depot_neuf
gitea GET "/repos/$DEPOT" | python3 -c '
import json, sys
d = json.load(sys.stdin)
print("  %s, privé : %s, branche %s" % (d["full_name"], d["private"], d["default_branch"]))'
echo "\$ git log --oneline"
git_ log --oneline | sed 's/^/  /'
echo "\$ find . -name '*.yaml'"
(cd "$tmp/depot" && find . -name '*.yaml' | sort | sed 's|^\./|  |')

titre "2. L'Application Argo CD"
identifiants
debut=$(date +%s)
kubectl apply -f ../application.yaml >/dev/null
attend "$(git_ rev-parse HEAD)"
echo "  boutique-recette : $(etat) ; $(($(date +%s) - debut)) s après sa création"
kubectl -n "$NS" get deployments --no-headers -o custom-columns=NOM:.metadata.name,PRETES:.status.readyReplicas,IMAGE:.spec.template.spec.containers[0].image |
	sed 's/^/  /'

titre "3. Un commit change la recette ; Argo CD est prévenu"
python3 - "$tmp/depot/overlays/recette/kustomization.yaml" <<'PY'
import sys
p = sys.argv[1]; s = open(p, encoding="utf-8").read()
s = s.replace("      - LOG_LEVEL=DEBUG", "      - LOG_LEVEL=WARN")
s += "replicas:\n  - name: boutique\n    count: 2\n"
open(p, "w", encoding="utf-8").write(s)
PY
git_ commit -q -am "Recette : deux copies, journal en WARN"
echo "\$ git show --stat HEAD"
git_ show --stat --format='  %h %s' HEAD | sed '/^$/d; s/^ \([^ ]\)/  \1/'
git_ push -q origin main 2>&1 | grep -v '^remote:' || true
debut=$(date +%s)
rafraichit
attend "$(git_ rev-parse HEAD)"
echo "  boutique-recette : $(etat) ; $(($(date +%s) - debut)) s après le push"
kubectl -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
echo "  boutique : $(kubectl -n "$NS" get deployment boutique -o jsonpath='{.status.readyReplicas}') copies prêtes, LOG_LEVEL=$(kubectl -n "$NS" get configmap \
	"$(kubectl -n "$NS" get deployment boutique -o jsonpath='{.spec.template.spec.containers[0].envFrom[0].configMapRef.name}')" -o jsonpath='{.data.LOG_LEVEL}')"

titre "4. Un autre commit, sans prévenir Argo CD"
sed -i 's/count: 2/count: 3/' "$tmp/depot/overlays/recette/kustomization.yaml"
git_ commit -q -am "Recette : trois copies"
git_ push -q origin main 2>&1 | grep -v '^remote:' || true
debut=$(date +%s)
attend "$(git_ rev-parse HEAD)"
echo "  boutique-recette : $(etat) ; $(($(date +%s) - debut)) s après le push"
r=$(kubectl -n argocd get configmap argocd-cm -o jsonpath='{.data.timeout\.reconciliation}')
echo "  relecture périodique du dépôt : ${r:-180s, la valeur par défaut}"
