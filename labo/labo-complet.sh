#!/usr/bin/env bash
# Le labo complet du livre (parties III à V) : un vrai cluster kubeadm de
# quatre machines virtuelles, monté par k8s-provisioner
# (https://github.com/gilmararaujo/k8s-provisioner) avec Vagrant et VirtualBox.
#
#   labo/labo-complet.sh recupere   clone k8s-provisioner à la version du livre
#   labo/labo-complet.sh demarre    crée et provisionne les VM (long : quatre VM et toute la plateforme)
#   labo/labo-complet.sh kubeconfig écrit ~/.kube/config-k8s-lab
#   labo/labo-complet.sh etat       nœuds du cluster
#   labo/labo-complet.sh urls       interfaces web du labo, leur compte, et si elles répondent
#   labo/labo-complet.sh mdp NOM    un mot de passe, lu dans Vault (NOM : voir « urls »)
#   labo/labo-complet.sh arrete     arrête les VM (vagrant halt)
#   labo/labo-complet.sh supprime   supprime les VM (vagrant destroy)
#   labo/labo-complet.sh redimensionne  applique la mémoire du livre à controlplane (vagrant reload)
#   labo/labo-complet.sh horloges   remet les VM à l'heure du poste, et règle leur synchronisation
#
# Prérequis : VirtualBox 7+, Vagrant 2.4+, Go 1.27+, kubectl ; 23 Go de
# mémoire et 10 processeurs pour les quatre VM. La configuration de l'hôte
# (DNS lab.internal, confiance dans les autorités du labo) demande sudo : la
# commande « demarre » les affiche à la fin, sans les lancer.
set -euo pipefail

racine=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=../versions.env
source "$racine/versions.env"
depot="$racine/labo/k8s-provisioner"
KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
# controlplane porte le serveur d'API, etcd, Prometheus, Grafana… : à 6 Go
# (le réglage de k8s-provisioner), il manque de mémoire, son serveur d'API
# ralentit et les contrôleurs perdent leur bail (constaté au chapitre III.4).
MEMOIRE_CONTROLPLANE=10240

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
		git -C "$depot" checkout -q -- vagrant/settings.yaml  # notre réglage, retiré
		git -C "$depot" -c advice.detachedHead=false checkout -q "$K8S_PROVISIONER_REF"
	else
		git -c advice.detachedHead=false clone -q --branch "$K8S_PROVISIONER_REF" "$K8S_PROVISIONER_REPO" "$depot"
	fi
	echo "k8s-provisioner $(git -C "$depot" describe --tags) dans $depot"
	dimensionne
}

# dimensionne donne MEMOIRE_CONTROLPLANE à controlplane dans settings.yaml
dimensionne() {
	awk -v m="$MEMOIRE_CONTROLPLANE" '
		/- name:/ { cp = ($0 ~ /"controlplane"/) }
		cp && /memory:/ { sub(/"[0-9]+"/, "\"" m "\"") }
		{ print }' "$depot/vagrant/settings.yaml" >"$depot/vagrant/settings.yaml.tmp"
	mv "$depot/vagrant/settings.yaml.tmp" "$depot/vagrant/settings.yaml"
}

# redimensionne applique le réglage à un labo déjà créé : controlplane redémarre
redimensionne() {
	dimensionne
	(cd "$depot/vagrant" && GOWORK=off vagrant reload controlplane)
	(cd "$depot" && ./build/k8s-provisioner vbox promisc)
	KUBECONFIG=$KUBECONFIG_LABO kubectl wait --for=condition=Ready node/controlplane --timeout=600s
}

# Les VM règlent leur heure par les additions de VirtualBox (VBoxService),
# qui écartent systemd-timesyncd. Par défaut, VBoxService ne remet l'horloge
# d'un coup qu'au-delà de 20 minutes d'écart, et rattrape lentement en deçà :
# après une mise en veille du poste, les VM ont gardé deux minutes de retard
# pendant des heures (constaté au chapitre IV.6). Seuil à une seconde, et
# remise à l'heure au réveil d'une VM.
VMS="Storage Master Node01 Node02"
horloges() {
	local vm m v
	for vm in $VMS; do
		VBoxManage guestproperty set "$vm" "/VirtualBox/GuestAdd/VBoxService/--timesync-set-threshold" 1000
		VBoxManage guestproperty set "$vm" "/VirtualBox/GuestAdd/VBoxService/--timesync-set-on-restore" 1
	done
	for m in storage controlplane node01 node02; do
		(cd "$depot/vagrant" && GOWORK=off vagrant ssh "$m" -c 'sudo systemctl restart vboxadd-service' 2>/dev/null)
	done
	sleep 10
	for m in storage controlplane node01 node02; do
		v=$(cd "$depot/vagrant" && GOWORK=off vagrant ssh "$m" -c 'date -u +%s' 2>/dev/null | tr -d '\r')
		echo "$m : écart avec le poste $(($(date -u +%s) - v)) s"
	done
}

demarre() {
	prerequis
	[ -d "$depot/.git" ] || recupere
	dimensionne
	# GOWORK=off : le go.work du livre engloberait le clone et bloquerait sa
	# compilation (déclenchée par vagrant up).
	(cd "$depot/vagrant" && GOWORK=off vagrant up)
	# MetalLB a besoin du mode promiscuité sur les cartes réseau des VM
	(cd "$depot" && GOWORK=off go build -o build/k8s-provisioner . && ./build/k8s-provisioner vbox promisc)
	horloges
	kubeconfig
	cat <<EOF

Labo prêt. Étape à faire avec sudo, depuis $depot/vagrant (voir l'annexe C
et la sortie de vagrant up ci-dessus) ; les certificats une fois, les deux
lignes resolvectl après chaque redémarrage du poste :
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

# Les interfaces web : nom, URL, compte, et NOM à passer à « mdp »
# (« - » : pas de connexion). Grafana, Argo CD et Gitea acceptent aussi le
# compte unique de Keycloak (sso), par leur bouton « Keycloak ».
INTERFACES="
Grafana|https://grafana.lab.internal/|admin|grafana
Argo CD|https://argocd.lab.internal/|admin|argocd
Gitea|https://gitea.lab.internal:3000/|labadmin|gitea
Keycloak|https://keycloak.lab.internal/admin/|admin|keycloak
Vault|https://vault.lab.internal:8200/ui/|jeton racine|vault
Prometheus|https://prometheus.lab.internal/|-|-
Alertmanager|https://alertmanager.lab.internal/|-|-
Kiali|https://kiali.lab.internal/kiali/|-|-
SSO (Keycloak)|grafana, argocd, gitea|k8sadmin|sso
"

urls() {
	printf '%-14s %-38s %-13s %-9s %s\n' INTERFACE URL COMPTE MDP RÉPOND
	echo "$INTERFACES" | grep . | while IFS='|' read -r nom url compte cle; do
		etat=""
		case "$url" in
		https://*) etat=$(curl -s --compressed -o /dev/null --max-time 5 -w '%{http_code}' "$url" || true) ;;
		esac
		printf '%-14s %-38s %-13s %-9s %s\n' "$nom" "$url" "$compte" "$cle" "$etat"
	done
	echo
	echo "Un mot de passe : labo/labo-complet.sh mdp NOM (ou make labo-complet-mdp N=NOM)."
	echo "Sans réponse ? Faire d'abord l'étape sudo de l'annexe C (DNS lab.internal, certificats)."
}

mdp() {
	local chemin cle
	case "${1:-}" in
	grafana) chemin=grafana/admin cle=password ;;
	argocd) chemin=argocd/admin cle=password ;;
	gitea) chemin=gitea cle=admin_password ;;
	keycloak) chemin=keycloak/admin cle=password ;;
	sso) chemin=keycloak/users/k8sadmin cle=password ;;
	developpeur) chemin=keycloak/users/developer cle=password ;;
	vault)
		(cd "$depot/vagrant" && vagrant ssh storage -c 'sudo cat /etc/vault.d/vault-init.json' 2>/dev/null) |
			tr -d '\r' | sed -n 's/.*"root_token": *"\([^"]*\)".*/\1/p'
		return ;;
	*) echo "NOM : grafana, argocd, gitea, keycloak, sso, developpeur ou vault" >&2; exit 1 ;;
	esac
	(cd "$depot/vagrant" && vagrant ssh controlplane -c \
		"sudo k8s-provisioner vault get k8s-provisioner/$chemin $cle -c /etc/k8s-provisioner/config.yaml" 2>/dev/null) |
		tr -d '\r'
}

case "${1:-}" in
recupere) recupere ;;
demarre) demarre ;;
kubeconfig) kubeconfig ;;
etat) KUBECONFIG=$KUBECONFIG_LABO kubectl get nodes -o wide ;;
urls) urls ;;
mdp) mdp "${2:-}" ;;
arrete) (cd "$depot/vagrant" && vagrant halt) ;;
supprime) (cd "$depot/vagrant" && vagrant destroy -f) ;;
redimensionne) redimensionne ;;
horloges) horloges ;;
*)
	sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
	exit 1
	;;
esac
