#!/usr/bin/env bash
# Chapitre V.7.2 : HelmRelease, de vraies releases Helm.
#   make labo-complet && ./demo.sh
#
# 1. La boutique et la vitrine en HelmRelease (../helmreleases.yaml) :
#    dependsOn, et ce que Helm en sait.
# 2. Un commit change les valeurs de la recette : une nouvelle révision.
# 3. Un commit casse l'image : la mise à jour échoue, Flux la défait.
#
# Labo complet par défaut (KUBECONFIG_LABO). Installe Flux s'il manque. Crée
# un dépôt Gitea, les objets de Flux et l'espace de noms boutique-recette,
# supprimés à la fin. Durée : environ 6 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap nettoie EXIT
historique() {   # l'historique de Helm, sans les dates
	helm history boutique -n "$NS" -o json | python3 -c '
import json, sys
print("  RÉVISION  STATUT            DESCRIPTION")
for r in json.load(sys.stdin):
    print("  %-9s %-17s %s" % (r["revision"], r["status"], r["description"][:46]))'
}
image() { kubectl -n "$NS" get deploy boutique -o jsonpath='{.spec.template.spec.containers[0].image}'; }
pousse_et_previens() {
	pousse
	reconcilie gitrepository boutique
	attend gitrepository boutique "$(git_ rev-parse HEAD)"
	reconcilie helmrelease boutique
}

../flux.sh >/dev/null
nettoie_cluster
depot_neuf
identifiants

titre "1. La boutique et la vitrine en HelmRelease"
debut=$(date +%s)
kubectl apply -f ../source.yaml -f ../helmreleases.yaml >/dev/null
until kubectl -n flux-system get helmrelease vitrine \
	-o jsonpath='{.status.conditions[?(@.type=="Ready")].status}' 2>/dev/null | grep -q True; do sleep 2; done
echo "  boutique : $(etat_hr boutique)"
echo "  vitrine  : $(etat_hr vitrine) ; $(($(date +%s) - debut)) s"
for d in boutique vitrine-podinfo; do
	kubectl -n "$NS" get deploy "$d" -o jsonpath='{.metadata.name} {.metadata.creationTimestamp}{"\n"}'
done | awk '{printf "  %-16s créé à %s\n", $1, substr($2, 12, 8)}'
kubectl -n "$NS" get deploy boutique \
	-o jsonpath='  boutique prête à {.status.conditions[?(@.type=="Available")].lastTransitionTime}{"\n"}' |
	sed -E 's/[0-9-]{10}T([0-9:]{8})Z/\1/'
echo "\$ helm list -n $NS"
helm list -n "$NS" -o json | python3 -c '
import json, sys
for r in json.load(sys.stdin):
    print("  %-9s révision %s, %s, %s" % (r["name"], r["revision"], r["status"], r["chart"]))'

titre "2. Un commit change les valeurs de la recette"
sed -i 's/logLevel: DEBUG/logLevel: WARN/' "$tmp/depot/helm/values-recette.yaml"
git_ commit -q -am "Recette : journal en WARN"
pousse_et_previens
until helm history boutique -n "$NS" 2>/dev/null | grep -q '^2 .*deployed'; do sleep 2; done
echo "  LOG_LEVEL : $(kubectl -n "$NS" get configmap boutique-config -o jsonpath='{.data.LOG_LEVEL}')"
historique

titre "3. Un commit casse l'image"
python3 - "$tmp/depot/helm/values-recette.yaml" <<'PY'
import sys
p = sys.argv[1]
open(p, "a", encoding="utf-8").write("image:\n  tag: 9.9.9-inexistante\n")
PY
git_ commit -q -am "Recette : une image qui n'existe pas"
debut=$(date +%s)
pousse_et_previens
until helm history boutique -n "$NS" -o json 2>/dev/null | python3 -c '
import json, sys
r = json.load(sys.stdin)[-1]
sys.exit(0 if r["status"] == "deployed" and r["description"].startswith("Rollback") else 1)'; do sleep 2; done
sleep 5
echo "  $(($(date +%s) - debut)) s après le push :"
echo "  $(etat_hr boutique)"
historique
echo "  image en place : $(image)"
kubectl -n "$NS" get pods -l app.kubernetes.io/name=boutique --no-headers | awk '{print "  " $1, $2, $3}'
