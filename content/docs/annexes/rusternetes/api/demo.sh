#!/usr/bin/env bash
# Annexe E.1 : la même API, une autre implémentation. Le même kubectl et les
# mêmes manifestes, sur rusternetes et sur le labo complet.
#   make labo-rusternetes && make labo-complet && ./demo.sh
#
# 1. Deux serveurs d'API : version, nœuds, types d'objets.
# 2. La boutique du chapitre III.5, appliquée telle quelle à rusternetes.
# 3. Ce qu'un cluster doit faire : remplacer une copie, mettre à jour,
#    revenir en arrière.
#
# Installe la boutique dans rusternetes (espace de noms boutique), supprimée
# à la fin ; ne fait que lire le labo complet. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap efface EXIT

titre "1. Deux serveurs d'API"
for c in "labo complet:$KUBECONFIG_LABO" "rusternetes:$KUBECONFIG_RUST"; do
	k=${c#*:}
	v=$(KUBECONFIG=$k kubectl get --raw /version | python3 -c 'import json,sys; print(json.load(sys.stdin)["gitVersion"])')
	n=$(KUBECONFIG=$k kubectl get nodes --no-headers | wc -l)
	t=$(KUBECONFIG=$k kubectl api-resources --no-headers | wc -l)
	printf '  %-13s version %-20s %s nœud(s), %3s types d objets\n' "${c%%:*}" "$v" "$n" "$t"
done | sed "s/d objets/d'objets/"

titre "2. La boutique, telle quelle"
efface
debut=$(date +%s)
(cd "$DOCS/application" && montre 10 kubectl apply -f ressources/boutique.yaml \
	-f stockage/volume/postgres-pvc.yaml)
kubectl -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
kubectl -n "$NS" wait --for=condition=Ready pod/client --timeout=300s >/dev/null
echo "  prête en $(($(date +%s) - debut)) s"
montre 2 kubectl exec -n boutique client -- curl -s boutique/produits/1
codes=$(for _ in $(seq 20); do
	kubectl -n "$NS" exec client -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' boutique/produits
done | sort | uniq -c | awk '{printf "%s × %s ", $1, $2}')
echo "  20 requêtes : $codes"

titre "3. Remplacer, mettre à jour, revenir en arrière"
p=$(kubectl -n "$NS" get pods -l app=boutique -o jsonpath='{.items[0].metadata.name}')
montre 2 kubectl delete pod "$p" -n boutique
kubectl -n "$NS" rollout status deployment/boutique --timeout=120s >/dev/null
echo "  copies après la suppression : $(kubectl -n "$NS" get pods -l app=boutique --no-headers | wc -l)"
montre 2 kubectl set env deploy/boutique -n boutique NIVEAU_JOURNAL=debug
montre 2 kubectl rollout status deploy/boutique -n boutique --timeout=180s \| tail -1
montre 2 kubectl rollout undo deploy/boutique -n boutique
montre 2 kubectl rollout status deploy/boutique -n boutique --timeout=180s \| tail -1
echo "  révisions : $(kubectl -n "$NS" get rs -l app=boutique -o jsonpath='{range .items[*]}{.metadata.annotations.deployment\.kubernetes\.io/revision} {end}')"
