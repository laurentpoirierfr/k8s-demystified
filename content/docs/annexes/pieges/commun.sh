# Fonctions communes aux démonstrations de l'annexe D (à charger par « . »).
# Tout se passe dans l'espace de noms pieges, supprimé à la fin. Labo
# complet par défaut (KUBECONFIG_LABO).

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
NS=pieges
BUSYBOX=docker.io/library/busybox:1.37
titre() { printf '\n== %s\n' "$1"; }
efface() {
	kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! kubectl get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
neuf() {
	efface
	kubectl create namespace "$NS" >/dev/null
	until kubectl -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
}
# montre N COMMANDE : la commande, puis sa sortie (N lignes au plus)
montre() {
	local n=$1; shift
	echo "\$ $*" | fold -s -w 74 | sed -e '$!s/ *$/ \\/' -e '2,$s/^/    /'
	{ bash -c "$*" 2>&1 || true; } | fold -s -w 80 | head -"$n" | sed 's/ *$//' || true
}
k() { kubectl -n "$NS" "$@"; }
