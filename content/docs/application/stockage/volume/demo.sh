#!/usr/bin/env bash
# Chapitre III.2.1 : des données qui survivent au pod.
#   make labo-complet && ./demo.sh
#
# Pour chaque variante de PostgreSQL (sans volume, emptyDir, PVC) : on vend
# deux moulins, puis on regarde ce qui reste de la base après un redémarrage
# du conteneur, puis après la suppression du pod (le nouveau pod est envoyé
# sur un autre nœud).
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin, et rend leurs pods aux nœuds
# mis de côté (cordon). Durée : environ 5 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
NS=boutique
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
rends_noeuds() { k get nodes -o name | while read -r n; do k uncordon "$n" >/dev/null 2>&1 || true; done; }
trap 'rends_noeuds; efface' EXIT

# le pod PostgreSQL en service, son nœud
pod_pg() { k -n "$NS" get pods -l app=postgres --field-selector=status.phase=Running -o jsonpath='{.items[0].metadata.name}'; }
noeud_pg() { k -n "$NS" get pods -l app=postgres --field-selector=status.phase=Running -o jsonpath='{.items[0].spec.nodeName}'; }
pg_pret() {
	until [ "$(k -n "$NS" get pods -l app=postgres -o jsonpath='{range .items[*]}{.status.containerStatuses[0].ready}{" "}{.metadata.deletionTimestamp}{"\n"}{end}' | grep -c '^true $')" = 1 ]; do sleep 1; done
	sleep 2
}
# ce qui reste dans la base : le stock de moulins et le nombre de commandes
etat() {
	local r
	if r=$(k -n "$NS" exec "$(pod_pg)" -- psql -U postgres -tAF' ' -c \
		"SELECT (SELECT stock FROM produit WHERE id = 1), (SELECT count(*) FROM commande)" 2>/dev/null); then
		set -- $r
		printf 'stock %s, %s commande(s)' "$1" "$2"
	else
		printf 'base vide'
	fi
}
commande() {
	k -n "$NS" exec client -- curl -s -o /dev/null -w '%{http_code}' -X POST \
		-H 'Content-Type: application/json' -d '{"produit_id":1,"quantite":1}' http://boutique/commandes
}

efface
for variante in sans-volume emptydir pvc; do
	titre "PostgreSQL $variante"
	k apply -f boutique.yaml -f "postgres-$variante.yaml" >/dev/null
	pg_pret
	k -n "$NS" wait --for=condition=Available deployment/boutique --timeout=300s >/dev/null
	k -n "$NS" wait --for=condition=Ready pod/client --timeout=300s >/dev/null
	echo "deux moulins vendus (HTTP $(commande), $(commande))"
	echo "  au départ                     : $(etat) (sur $(noeud_pg))"

	# le conteneur s'arrête (une panne, un dépassement de mémoire) et redémarre
	k -n "$NS" exec "$(pod_pg)" -- su postgres -c 'pg_ctl stop -m fast' >/dev/null 2>&1 || true
	until [ "$(k -n "$NS" get pods -l app=postgres -o jsonpath='{.items[0].status.containerStatuses[0].restartCount}')" = 1 ]; do sleep 1; done
	pg_pret
	echo "  conteneur redémarré           : $(etat) (sur $(noeud_pg))"

	# le pod disparaît (nœud en maintenance) : son remplaçant va ailleurs
	ancien=$(noeud_pg)
	k cordon "$ancien" >/dev/null
	k -n "$NS" delete pod "$(pod_pg)" --wait=false >/dev/null
	sleep 2
	pg_pret
	echo "  pod supprimé, recréé ailleurs : $(etat) (sur $(noeud_pg))"
	rends_noeuds
	efface
done
