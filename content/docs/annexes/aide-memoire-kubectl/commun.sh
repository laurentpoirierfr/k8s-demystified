# Fonctions communes aux démonstrations de l'annexe B (à charger par « . »).
# La boutique du chapitre III.5 tourne dans l'espace de noms boutique,
# supprimé à la fin. Labo complet par défaut (KUBECONFIG_LABO).

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
DOCS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
NS=boutique
titre() { printf '\n== %s\n' "$1"; }
efface() {
	kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! kubectl get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
# montre N COMMANDE : la commande, puis sa sortie (N lignes au plus)
montre() {
	local n=$1; shift
	echo "\$ $*" | fold -s -w 74 | sed -e '$!s/ *$/ \\/' -e '2,$s/^/    /'
	{ bash -c "$*" 2>&1 || true; } | fold -s -w 80 | head -"$n" | sed 's/ *$//' || true
}
# la boutique du chapitre III.5 : deux copies, PostgreSQL, un pod client
boutique() {
	efface
	kubectl apply -f "$DOCS/application/ressources/boutique.yaml" \
		-f "$DOCS/application/stockage/volume/postgres-pvc.yaml" >/dev/null
	kubectl -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
	kubectl -n "$NS" wait --for=condition=Ready pod/client --timeout=300s >/dev/null
	kubectl -n "$NS" exec client -- sh -c \
		'for i in 1 2 3 4; do curl -s -o /dev/null boutique/produits; done'
}
