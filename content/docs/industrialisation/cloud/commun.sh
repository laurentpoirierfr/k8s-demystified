# Fonctions communes aux démonstrations du chapitre V.4 (à charger par « . »).
# Aucun cloud n'est appelé : tout tourne dans le labo complet, et aucun
# identifiant de cloud n'est lu ni écrit.

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
RACINE=$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)

titre() { printf '\n== %s\n' "$1"; }
# sur_controlplane COMMANDE : lance une commande sur la VM du plan de contrôle
sur_controlplane() {
	(cd "$RACINE/labo/k8s-provisioner/vagrant" &&
		GOWORK=off vagrant ssh controlplane -c "$1" 2>/dev/null) | tr -d '\r'
}
