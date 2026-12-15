#!/usr/bin/env bash
# La VM de rusternetes (annexe E), à part du labo complet.
#   labo/rusternetes.sh demarre     crée la VM, construit et lance rusternetes
#   labo/rusternetes.sh etat        la VM, le service, kubectl get nodes
#   labo/rusternetes.sh kubeconfig  écrit ~/.kube/config-rusternetes
#   labo/rusternetes.sh console     l'adresse de la console web
#   labo/rusternetes.sh journal     les dernières lignes du service
#   labo/rusternetes.sh arrete      arrête la VM (vagrant halt)
#   labo/rusternetes.sh supprime    supprime la VM (vagrant destroy)
#
# Prérequis : VirtualBox 7+, Vagrant 2.4+, kubectl ; 8 Go de mémoire et 6
# processeurs pour la VM. Le code de rusternetes n'est construit et lancé
# que dans la VM, jamais sur le poste.
set -euo pipefail

racine=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=../versions.env
source "$racine/versions.env"
export RUSTERNETES_REPO RUSTERNETES_REF RUSTERNETES_IP
vm="$racine/labo/rusternetes"
KUBECONFIG_RUST=${KUBECONFIG_RUST:-$HOME/.kube/config-rusternetes}
vagrant_() { (cd "$vm" && vagrant "$@"); }

kubeconfig() {
	mkdir -p "$(dirname "$KUBECONFIG_RUST")"
	KUBECONFIG=$KUBECONFIG_RUST kubectl config set-cluster rusternetes \
		--server="http://$RUSTERNETES_IP:6443" >/dev/null
	KUBECONFIG=$KUBECONFIG_RUST kubectl config set-context rusternetes \
		--cluster=rusternetes >/dev/null
	KUBECONFIG=$KUBECONFIG_RUST kubectl config use-context rusternetes >/dev/null
	echo "kubeconfig : $KUBECONFIG_RUST (export KUBECONFIG=$KUBECONFIG_RUST)"
}

case "${1:-}" in
demarre)
	vagrant_ up --provision
	kubeconfig
	echo "console : http://$RUSTERNETES_IP:6443/console/"
	;;
etat)
	vagrant_ status --machine-readable | awk -F, '$3 == "state" {print "VM : " $4}'
	vagrant_ ssh -c 'systemctl is-active rusternetes' 2>/dev/null | tr -d '\r' | sed 's/^/service : /'
	KUBECONFIG=$KUBECONFIG_RUST kubectl get nodes -o wide
	;;
kubeconfig) kubeconfig ;;
console) echo "http://$RUSTERNETES_IP:6443/console/" ;;
journal) vagrant_ ssh -c 'sudo journalctl -u rusternetes -n 40 --no-pager' 2>/dev/null | tr -d '\r' ;;
arrete) vagrant_ halt ;;
supprime) vagrant_ destroy -f ;;
*) sed -n '2,12p' "$0"; exit 1 ;;
esac
