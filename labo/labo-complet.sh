#!/usr/bin/env bash
# Le labo complet du livre (parties III à V) : un vrai cluster kubeadm de
# quatre machines virtuelles, monté par k8s-provisioner
# (https://github.com/gilmararaujo/k8s-provisioner) avec Vagrant et VirtualBox.
#
#   labo/labo-complet.sh recupere   clone k8s-provisioner à la version du livre
#   labo/labo-complet.sh demarre    crée et provisionne les VM (long : quatre VM et toute la plateforme)
#   labo/labo-complet.sh kubeconfig écrit ~/.kube/config-k8s-lab
#   labo/labo-complet.sh etat       nœuds du cluster
#   labo/labo-complet.sh arrete     arrête les VM (vagrant halt)
#   labo/labo-complet.sh supprime   supprime les VM (vagrant destroy)
#
# Prérequis : VirtualBox 7+, Vagrant 2.4+, Go 1.27+, kubectl ; environ 20 Go de
# mémoire et 9 processeurs pour les quatre VM. La configuration de l'hôte
# (DNS lab.internal, confiance dans les autorités du labo) demande sudo : la
# commande « demarre » les affiche à la fin, sans les lancer.
set -euo pipefail

racine=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=../versions.env
source "$racine/versions.env"
depot="$racine/labo/k8s-provisioner"
KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}

prerequis() {
	local manque=0
	for outil in git vagrant VBoxManage go kubectl; do
		command -v "$outil" >/dev/null || { echo "manque : $outil" >&2; manque=1; }
	done
	[ "$manque" = 0 ] || { echo "voir l'annexe C du livre (labo complet)" >&2; exit 1; }
}

recupere() {
	if [ -d "$depot/.git" ]; then
		git -C "$depot" fetch -q --tags origin
		git -C "$depot" -c advice.detachedHead=false checkout -q "$K8S_PROVISIONER_REF"
	else
		git -c advice.detachedHead=false clone -q --branch "$K8S_PROVISIONER_REF" "$K8S_PROVISIONER_REPO" "$depot"
	fi
	echo "k8s-provisioner $(git -C "$depot" describe --tags) dans $depot"
}

demarre() {
	prerequis
	[ -d "$depot/.git" ] || recupere
	# GOWORK=off : le go.work du livre engloberait le clone et bloquerait sa
	# compilation (déclenchée par vagrant up).
	(cd "$depot/vagrant" && GOWORK=off vagrant up)
	# MetalLB a besoin du mode promiscuité sur les cartes réseau des VM
	(cd "$depot" && GOWORK=off go build -o build/k8s-provisioner . && ./build/k8s-provisioner vbox promisc)
	kubeconfig
	cat <<EOF

Labo créé. Étape à faire une fois, avec sudo, depuis $depot/vagrant
(voir l'annexe C et la sortie de vagrant up ci-dessus) :
  sudo resolvectl dns vboxnet0 192.168.56.20 && sudo resolvectl domain vboxnet0 '~lab.internal'
  sudo cp certs/*.crt /usr/local/share/ca-certificates/ && sudo update-ca-certificates
Puis : export KUBECONFIG=$KUBECONFIG_LABO
EOF
}

kubeconfig() {
	mkdir -p "$(dirname "$KUBECONFIG_LABO")"
	(cd "$depot/vagrant" && vagrant ssh controlplane -c 'sudo cat /etc/kubernetes/admin.conf') >"$KUBECONFIG_LABO"
	chmod 600 "$KUBECONFIG_LABO"
	echo "kubeconfig : $KUBECONFIG_LABO"
}

case "${1:-}" in
recupere) recupere ;;
demarre) demarre ;;
kubeconfig) kubeconfig ;;
etat) KUBECONFIG=$KUBECONFIG_LABO kubectl get nodes -o wide ;;
arrete) (cd "$depot/vagrant" && vagrant halt) ;;
supprime) (cd "$depot/vagrant" && vagrant destroy -f) ;;
*)
	sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'
	exit 1
	;;
esac
