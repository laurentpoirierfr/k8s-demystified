#!/usr/bin/env bash
# Chapitre I.3.1 : ce qu'une seule machine sait faire sans orchestrateur.
#   ./demo.sh                 (podman, ou docker : MOTEUR=docker ./demo.sh)
#
# 1. --restart=always : un conteneur tué est relancé, sur la même machine.
# 2. Un arrêt demandé (stop) n'est pas relancé.
# 3. Trois copies de la boutique : trois ports à choisir, et aucune
#    répartition des requêtes entre elles.
#
# Tout ce qui est créé est supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)

MOTEUR=${MOTEUR:-$(command -v podman || command -v docker)}
m() { "$MOTEUR" "$@"; }
BOUTIQUE=localhost/boutique:dev

nettoie() { m rm -f p-seule p-copie-1 p-copie-2 p-copie-3 >/dev/null 2>&1 || true; }
trap nettoie EXIT
nettoie
titre() { printf '\n== %s\n' "$1"; }
etat() { m inspect --format '{{.State.Status}}, redémarrages : {{.RestartCount}}, pid {{.State.Pid}}' "$1"; }

m build -q -t "$BOUTIQUE" "$racine/exemples/boutique" >/dev/null
echo "Moteur : $(m --version)"

titre "1. Un conteneur tué est relancé (--restart=always)"
m run -d --name p-seule --restart=always -e PGHOST=127.0.0.1 -e DELAI_ARRET=0 "$BOUTIQUE" >/dev/null
sleep 1
echo "avant      : $(etat p-seule)"
pid=$(m inspect --format '{{.State.Pid}}' p-seule)
debut=$(date +%s%N)
kill -9 "$pid" # panne simulée : le processus meurt
until [ "$(m inspect --format '{{.RestartCount}}' p-seule)" -ge 1 ] &&
	[ "$(m inspect --format '{{.State.Status}}' p-seule)" = running ]; do sleep 0.05; done
echo "après kill : $(etat p-seule)  ($((($(date +%s%N) - debut) / 1000000)) ms)"

titre "2. Un arrêt demandé n'est pas relancé"
m stop p-seule >/dev/null
sleep 2
echo "après stop : $(etat p-seule)"

titre "3. Trois copies de la boutique"
for i in 1 2 3; do
	m run -d --name "p-copie-$i" -p "1810$i:8080" -e PGHOST=127.0.0.1 "$BOUTIQUE" >/dev/null
done
sleep 1
m ps --filter name=p-copie --format '{{.Names}}\t{{.Ports}}' | sort
echo
for i in 1 2 3; do
	echo "localhost:1810$i → pod $(curl -s "localhost:1810$i/" | sed -E 's/.*"pod":"([^"]*)".*/\1/')"
done
echo "une adresse commune aux trois copies : aucune"
