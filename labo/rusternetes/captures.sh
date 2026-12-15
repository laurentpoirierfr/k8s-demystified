#!/usr/bin/env bash
# Annexe E : capture les vues de la console web de rusternetes, avec Chrome
# sans interface (sur le poste : il ne fait qu'afficher la page servie par la
# VM). Firefox capture trop tôt, avant que la console ait lu l'API ; Chrome
# attend, grâce au temps virtuel.
#   labo/rusternetes/captures.sh DOSSIER [vue…]
# Vues par défaut : overview topology workloads networking storage nodes
# config rbac events explore.
set -euo pipefail
racine=$(cd "$(dirname "$0")/../.." && pwd)
# shellcheck source=../../versions.env
source "$racine/versions.env"
dossier=${1:?usage : captures.sh DOSSIER [vue…]}
shift
vues=${*:-overview topology workloads networking storage nodes config rbac events explore}
chrome=$(command -v google-chrome || command -v chromium || command -v chromium-browser)
mkdir -p "$dossier"
profil=$(mktemp -d)
trap 'rm -rf "$profil"' EXIT
for vue in $vues; do
	chemin=$vue
	[ "$vue" = overview ] && chemin=
	"$chrome" --headless=new --disable-gpu --hide-scrollbars --user-data-dir="$profil" \
		--window-size=1600,1000 --virtual-time-budget=20000 \
		--screenshot="$dossier/console-$vue.png" \
		"http://$RUSTERNETES_IP:6443/console/$chemin" >/dev/null 2>&1
	echo "$dossier/console-$vue.png"
done
