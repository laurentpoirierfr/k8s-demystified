# Fonctions communes aux démonstrations de l'annexe E (à charger par « . »).
# Deux clusters : rusternetes, dans sa VM (make labo-rusternetes), et, pour
# comparer, le labo complet (make labo-complet). La boutique du chapitre
# III.5 est installée dans l'espace de noms boutique de rusternetes, et
# supprimée à la fin.

KUBECONFIG_RUST=${KUBECONFIG_RUST:-$HOME/.kube/config-rusternetes}
KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_RUST
DOCS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
RACINE=$(cd "$DOCS/../.." && pwd)
NS=boutique
titre() { printf '\n== %s\n' "$1"; }
# montre N COMMANDE : la commande, puis sa sortie (N lignes au plus)
montre() {
	local n=$1; shift
	echo "\$ $*" | fold -s -w 74 | sed -e '$!s/ *$/ \\/' -e '2,$s/^/    /'
	{ bash -c "$*" 2>&1 || true; } | fold -s -w 80 | head -"$n" | sed 's/ *$//' || true
}
efface() {
	kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	for _ in $(seq 120); do
		kubectl get namespace "$NS" >/dev/null 2>&1 || break
		sleep 1
	done
	# le kubelet de rusternetes arrête les conteneurs après coup, et les
	# nomme sans l'espace de noms : un pod recréé trop tôt sous le même nom
	# serait arrêté avec l'ancien (constaté, annexe E.3)
	sleep 35
}
# la boutique du chapitre III.5, telle quelle
boutique() {
	efface
	kubectl apply -f "$DOCS/application/ressources/boutique.yaml" \
		-f "$DOCS/application/stockage/volume/postgres-pvc.yaml" >/dev/null
	kubectl -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
	kubectl -n "$NS" wait --for=condition=Ready pod/client --timeout=300s >/dev/null
}
