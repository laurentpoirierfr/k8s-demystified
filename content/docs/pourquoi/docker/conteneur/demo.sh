#!/usr/bin/env bash
# Chapitre I.2.2 : la vie d'un conteneur, avec la boutique et sa base.
#   ./demo.sh                 (podman, ou docker : MOTEUR=docker ./demo.sh)
#
# 1. Un réseau, PostgreSQL et la boutique : les conteneurs se trouvent par leur nom.
# 2. Ce que le moteur sait d'eux : état, ports, journaux.
# 3. Entrer dans un conteneur sans shell.
# 4. Les états : créé, démarré, arrêté, supprimé.
# 5. Arrêter proprement (SIGTERM) ou tuer (SIGKILL).
#
# Tout ce qui est créé est supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)

MOTEUR=${MOTEUR:-$(command -v podman || command -v docker)}
m() { "$MOTEUR" "$@"; }
BOUTIQUE=localhost/boutique:dev
PG=docker.io/library/postgres:18-alpine
PORT=18091

nettoie() {
	m kill d-boutique d-db d-etats d-kill >/dev/null 2>&1 || true
	m rm -f d-boutique d-db d-etats d-kill >/dev/null 2>&1 || true
	m network rm d-reseau >/dev/null 2>&1 || true
}
trap nettoie EXIT
nettoie
titre() { printf '\n== %s\n' "$1"; }
etat() { m inspect --format '{{.State.Status}}' "$1" 2>/dev/null || echo "(n'existe plus)"; }

m build -q -t "$BOUTIQUE" "$racine/exemples/boutique" >/dev/null
m pull -q "$PG" >/dev/null
echo "Moteur : $(m --version)"

titre "1. Un réseau, la base et l'API"
m network create d-reseau >/dev/null
m run -d --name d-db --network d-reseau -e POSTGRES_PASSWORD=demo "$PG" >/dev/null
m run -d --name d-boutique --network d-reseau -p "$PORT:8080" \
	-e PGHOST=d-db -e PGUSER=postgres -e PGPASSWORD=demo -e PGDATABASE=postgres "$BOUTIQUE" >/dev/null
until curl -sf "localhost:$PORT/readyz" >/dev/null; do sleep 0.5; done
echo "GET  /          $(curl -s "localhost:$PORT/")"
echo "POST /commandes $(curl -s -X POST "localhost:$PORT/commandes" -d '{"produit_id":2,"quantite":1}')"

titre "2. Ce que le moteur sait des conteneurs"
m ps --filter name=d- --format '{{.Names}}\t{{.Status}}\t{{.Ports}}' |
	sed -E 's/Up [^\t]*/en marche/' | sort
echo
echo "Journal de la boutique (une ligne JSON par événement, sans time ni level) :"
m logs d-boutique 2>&1 | grep -E '"(démarrage|prêt)"|commandes' | sed -E 's/"time":"[^"]*",//; s/"level":"[^"]*",//'

titre "3. Entrer dans un conteneur"
echo "\$ $(basename "$MOTEUR") exec d-boutique sh"
m exec d-boutique sh 2>&1 | sed -E 's/^Error: //; s/: No such file.*//' || true
echo "\$ $(basename "$MOTEUR") exec d-db psql -U postgres -tAc 'SELECT count(*) FROM commande'"
m exec d-db psql -U postgres -tAc 'SELECT count(*) FROM commande'

titre "4. Les états d'un conteneur"
m create --name d-etats docker.io/library/alpine:3.22 sleep 300 >/dev/null
echo "create  → $(etat d-etats)"
m start d-etats >/dev/null
echo "start   → $(etat d-etats)"
m stop -t 0 d-etats >/dev/null
echo "stop    → $(etat d-etats)   (code de sortie $(m inspect --format '{{.State.ExitCode}}' d-etats))"
m start d-etats >/dev/null
echo "start   → $(etat d-etats)   (le même conteneur repart)"
m kill d-etats >/dev/null && m rm d-etats >/dev/null
echo "rm      → $(etat d-etats)"

titre "5. Arrêter proprement ou tuer"
debut=$(date +%s%N)
m stop -t 30 d-boutique >/dev/null
echo "stop : $(((($(date +%s%N) - debut)) / 1000000)) ms, code de sortie $(m inspect --format '{{.State.ExitCode}}' d-boutique)"
m logs d-boutique 2>&1 | grep -oE '"msg":"arrêt[^"]*"(,"delai_arret":"[^"]*")?' | sed 's/^/  journal : /'
m run -d --name d-kill --network d-reseau -e PGHOST=d-db -e PGUSER=postgres -e PGPASSWORD=demo "$BOUTIQUE" >/dev/null
sleep 2
debut=$(date +%s%N)
m kill d-kill >/dev/null
m wait d-kill >/dev/null 2>&1 || true
echo "kill : $(((($(date +%s%N) - debut)) / 1000000)) ms, code de sortie $(m inspect --format '{{.State.ExitCode}}' d-kill)"
m logs d-kill 2>&1 | grep -qE '"msg":"arrêt' && echo "  journal : arrêt journalisé" || echo "  journal : rien, le processus n'a pas eu le temps de s'arrêter"
