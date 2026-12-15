#!/usr/bin/env bash
# Annexe F.2 : vérifier le plugin, le dépanner, le retirer.
#   make labo-complet && ./demo.sh
#
# 1. Une Application qui se trompe de nom de plugin.
# 2. Le bon nom : ce que dit le journal du conteneur helmfile.
# 3. Le plugin retiré (comme après une réinstallation d'Argo CD), puis remis.
#
# Labo complet par défaut (KUBECONFIG_LABO). Reprend le dépôt Gitea et
# l'Application de la recette du chapitre V.6, supprimés à la fin ; laisse le
# plugin installé. Durée : environ 4 minutes.
set -euo pipefail
cd "$(dirname "$0")"
v6=$(git rev-parse --show-toplevel)/content/docs/industrialisation/argocd-helmfile
# shellcheck source=../../../industrialisation/argocd-helmfile/commun.sh
. "$v6/commun.sh"
trap nettoie EXIT
erreur() {   # le premier message d'erreur de l'Application, sans le bruit
	until kubectl -n argocd get application boutique-recette \
		-o jsonpath='{.status.conditions[*].type}' 2>/dev/null | grep -q ComparisonError; do sleep 1; done
	kubectl -n argocd get application boutique-recette -o jsonpath='{.status.conditions[0].message}' |
		python3 -c '
import re, sys
m = sys.stdin.read()
for motif in (r"could not find cmp-server plugin with name \"[^\"]*\"", r"dial unix \S*/(\S+\.sock): (.*)$"):
    t = re.search(motif, m)
    if t: print("   ", t.group(0).replace("/home/argocd/cmp-server", "…"))'
}
pod_rs() {
	kubectl -n argocd get pods -l app.kubernetes.io/name=argocd-repo-server \
		--field-selector=status.phase=Running --sort-by=.metadata.creationTimestamp \
		-o jsonpath='{.items[-1:].metadata.name}'
}

"$RACINE/labo/argocd-helmfile.sh" installe >/dev/null
nettoie_cluster
depot_neuf
identifiants

titre "1. Un nom de plugin qui n'existe pas"
sed 's/name: helmfile /name: helmfil  /' "$v6/application.yaml" | kubectl apply -f - >/dev/null
echo "  spec.source.plugin.name : $(kubectl -n argocd get application boutique-recette -o jsonpath='{.spec.source.plugin.name}')"
echo "  boutique-recette : $(etat boutique-recette)"
erreur
kubectl -n argocd delete application boutique-recette --wait=true >/dev/null

titre "2. Le bon nom, et le journal du plugin"
kubectl apply -f "$v6/application.yaml" >/dev/null
attend boutique-recette "$(git_ rev-parse HEAD)"
echo "  boutique-recette : $(etat boutique-recette)"
kubectl -n argocd logs "$(pod_rs)" -c helmfile | python3 -c '
import json, sys
for l in sys.stdin:
    try: m = json.loads(l).get("msg", "")
    except ValueError: continue
    if m.startswith(("Generating", "sh -c", "Plugin command")):
        m = m.replace("\\\"", "\"")
        print("   ", m if len(m) <= 74 else m[:73] + "…")' | tail -3

titre "3. Le plugin retiré, puis remis"
"$RACINE/labo/argocd-helmfile.sh" supprime | sed 's/^/  /'
kubectl -n argocd annotate application boutique-recette argocd.argoproj.io/refresh=hard --overwrite >/dev/null
echo "  boutique-recette, relue : $(etat boutique-recette)"
erreur
kubectl -n boutique-recette get deployments --no-headers | awk '{print "  toujours là : " $1, $2}'
"$RACINE/labo/argocd-helmfile.sh" installe | sed 's/^/  /'
debut=$(date +%s)
kubectl -n argocd annotate application boutique-recette argocd.argoproj.io/refresh=hard --overwrite >/dev/null
until ! kubectl -n argocd get application boutique-recette -o jsonpath='{.status.conditions[*].type}' |
	grep -q ComparisonError && [ "$(kubectl -n argocd get application boutique-recette -o jsonpath='{.status.sync.status}')" = Synced ]; do sleep 2; done
echo "  $(($(date +%s) - debut)) s après la réinstallation : $(etat boutique-recette)"
