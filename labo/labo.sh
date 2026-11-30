#!/usr/bin/env bash
# Le labo du livre : un cluster minikube de trois nœuds (un control plane et
# deux workers) sur le poste, avec metrics-server, pour tous les exercices.
#
#   labo/labo.sh demarre     crée ou redémarre le cluster
#   labo/labo.sh etat        nœuds et pods système
#   labo/labo.sh image       construit l'image boutique et la charge dans le cluster
#   labo/labo.sh essai       lance la boutique et sa base, vérifie qu'elle répond, puis nettoie
#   labo/labo.sh arrete      arrête le cluster (le garde pour la prochaine fois)
#   labo/labo.sh supprime    supprime le cluster
#
# Variables : PROFIL (k8s-demystified), DRIVER (podman ; docker aussi possible),
# NOEUDS (3), CPUS (2 par nœud), MEMOIRE (3g par nœud).
set -euo pipefail

racine=$(cd "$(dirname "$0")/.." && pwd)
# shellcheck source=../versions.env
source "$racine/versions.env"

PROFIL=${PROFIL:-k8s-demystified}
DRIVER=${DRIVER:-podman}
NOEUDS=${NOEUDS:-3}
CPUS=${CPUS:-2}
MEMOIRE=${MEMOIRE:-3g}
# Podman préfixe les images locales par « localhost/ » ; sans ce préfixe,
# containerd chercherait docker.io/library/boutique:dev (ErrImageNeverPull).
IMAGE=localhost/boutique:dev

mk() { minikube -p "$PROFIL" "$@"; }
k() { kubectl --context "$PROFIL" "$@"; }

prerequis() {
	local manque=0
	for outil in minikube kubectl "$DRIVER"; do
		command -v "$outil" >/dev/null || { echo "manque : $outil" >&2; manque=1; }
	done
	[ "$manque" = 0 ] || exit 1
	local v
	v=$(minikube version --short 2>/dev/null || true)
	[ "$v" = "$MINIKUBE_VERSION" ] || echo "note : minikube $v (version du livre : $MINIKUBE_VERSION)"
}

demarre() {
	prerequis
	if mk status >/dev/null 2>&1; then
		echo "le cluster $PROFIL tourne déjà"
	else
		mk start --driver="$DRIVER" --container-runtime=containerd \
			--kubernetes-version="$KUBERNETES_VERSION" \
			--nodes="$NOEUDS" --cpus="$CPUS" --memory="$MEMOIRE"
	fi
	mk addons enable metrics-server >/dev/null
	# Comme dans un vrai cluster, le control plane ne reçoit pas les pods des
	# applications : la capitainerie ne porte aucun conteneur.
	k taint nodes "$PROFIL" node-role.kubernetes.io/control-plane:NoSchedule --overwrite >/dev/null
	k wait --for=condition=Ready nodes --all --timeout=180s
	etat
}

etat() {
	k get nodes -o wide
	echo
	k get pods -n kube-system
}

image() {
	local archive
	archive=$(mktemp --suffix=.tar)
	trap 'rm -f "$archive"' RETURN
	"$DRIVER" build -t "$IMAGE" --build-arg VERSION=dev "$racine/exemples/boutique"
	"$DRIVER" save -o "$archive" "$IMAGE"
	mk image load "$archive"
	echo "image chargée : $IMAGE"
}

# essai : vérifie que le labo sait faire tourner la boutique. Ce n'est pas un
# exercice du livre : les manifestes viennent au fil des chapitres.
essai() {
	local ns=essai-labo
	trap 'k delete namespace '"$ns"' --wait=false >/dev/null 2>&1 || true' EXIT
	k create namespace "$ns" --dry-run=client -o yaml | k apply -f - >/dev/null
	k -n "$ns" run postgres --image="$POSTGRES_IMAGE" --env=POSTGRES_PASSWORD=essai --port=5432 >/dev/null
	k -n "$ns" expose pod postgres --port=5432 >/dev/null
	k -n "$ns" run boutique --image="$IMAGE" --image-pull-policy=Never \
		--env=PGHOST=postgres --env=PGUSER=postgres --env=PGPASSWORD=essai --env=PGDATABASE=postgres \
		--port=8080 >/dev/null
	k -n "$ns" wait --for=condition=Ready pod/boutique pod/postgres --timeout=180s >/dev/null
	echo "pods :"
	k -n "$ns" get pods -o wide
	echo
	k -n "$ns" port-forward pod/boutique 18080:8080 >/dev/null 2>&1 &
	local pf=$!
	local ok=1
	for _ in $(seq 1 30); do
		if curl -sf localhost:18080/readyz >/dev/null; then ok=0; break; fi
		sleep 1
	done
	if [ "$ok" = 0 ]; then
		echo "GET /          $(curl -s localhost:18080/)"
		echo "GET /readyz    $(curl -s localhost:18080/readyz)"
		echo "GET /produits  $(curl -s localhost:18080/produits | cut -c1-70)…"
	fi
	kill "$pf" 2>/dev/null || true
	[ "$ok" = 0 ] && echo "essai réussi" || { echo "échec : la boutique ne répond pas" >&2; exit 1; }
}

case "${1:-}" in
demarre) demarre ;;
etat) etat ;;
image) image ;;
essai) essai ;;
arrete) mk stop ;;
supprime) mk delete ;;
*)
	sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
	exit 1
	;;
esac
