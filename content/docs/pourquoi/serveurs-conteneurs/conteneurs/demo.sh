#!/usr/bin/env bash
# Chapitre I.1 : ce qu'est vraiment un conteneur, montré sur le poste.
#   ./demo.sh                 (podman, ou docker : MOTEUR=docker ./demo.sh)
#
# 1. Deux versions de PostgreSQL tournent côte à côte sur la même machine.
# 2. Le noyau est celui de l'hôte ; le nom de machine et les processus, non.
# 3. Un conteneur est un processus de l'hôte, visible avec ps.
# 4. Les limites de mémoire et de processeur sont des cgroups.
# 5. Taille des images, et temps de démarrage de l'API boutique.
#
# Les conteneurs créés sont supprimés à la fin. L'image de la boutique est
# construite depuis exemples/boutique/.
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)

MOTEUR=${MOTEUR:-$(command -v podman || command -v docker)}
m() { "$MOTEUR" "$@"; }
PG14=docker.io/library/postgres:14-alpine
PG18=docker.io/library/postgres:18-alpine
ALPINE=docker.io/library/alpine:3.22
BOUTIQUE=localhost/boutique:dev
PORT=18090

nettoie() { m rm -f demo-pg14 demo-pg18 demo-boutique >/dev/null 2>&1 || true; }
trap nettoie EXIT
nettoie

titre() { printf '\n== %s\n' "$1"; }

echo "Moteur : $(m --version)"
echo "Hôte   : $(uname -sr), $(nproc) processeurs"

titre "1. Deux versions de PostgreSQL sur la même machine"
m pull -q "$PG14" >/dev/null
m pull -q "$PG18" >/dev/null
m run -d --name demo-pg14 -e POSTGRES_PASSWORD=demo "$PG14" >/dev/null
m run -d --name demo-pg18 -e POSTGRES_PASSWORD=demo "$PG18" >/dev/null
for c in demo-pg14 demo-pg18; do
	until m exec "$c" pg_isready -U postgres -q 2>/dev/null; do sleep 1; done
done
sleep 2 # pg_isready répond avant la fin du script d'initialisation de l'image
for c in demo-pg14 demo-pg18; do
	printf '%-10s %s\n' "$c" "$(m exec "$c" psql -U postgres -tAc 'SHOW server_version')"
done
printf '%-11s %s\n' "hôte" "$(command -v postgres >/dev/null && postgres --version || echo 'aucun PostgreSQL installé')"

titre "2. Le noyau est partagé, le reste est isolé"
m pull -q "$ALPINE" >/dev/null
printf '%-28s %-25s %s\n' "" "hôte" "conteneur"  # « ô » compte pour deux octets
printf '%-28s %-24s %s\n' "noyau (uname -r)" "$(uname -r)" "$(m run --rm "$ALPINE" uname -r)"
printf '%-28s %-24s %s\n' "nom de machine" "$(hostname)" "$(m run --rm --hostname boutique "$ALPINE" hostname)"
printf '%-28s %-24s %s\n' "processus visibles" "$(ps -e --no-headers | wc -l)" "$(m run --rm "$ALPINE" sh -c 'ps -o pid= | wc -l')"
printf '%-28s %-24s %s\n' "PID de la commande" "(plusieurs milliers)" "$(m run --rm "$ALPINE" sh -c 'echo $$')"
printf '%-28s %-24s %s\n' "distribution (os-release)" "$(. /etc/os-release && echo "$ID $VERSION_ID")" \
	"$(m run --rm "$ALPINE" sh -c '. /etc/os-release && echo "$ID $VERSION_ID"')"

titre "3. Un conteneur est un processus de l'hôte"
m build -q -t "$BOUTIQUE" "$racine/exemples/boutique" >/dev/null
m run -d --name demo-boutique -p "$PORT:8080" -e PGHOST=127.0.0.1 -e DELAI_ARRET=0 "$BOUTIQUE" >/dev/null
pid=$(m inspect --format '{{.State.Pid}}' demo-boutique)
echo "PID vu par l'hôte : $pid"
read -r p u rss cmd < <(ps -o pid=,user=,rss=,args= -p "$pid")
echo "ps sur l'hôte     : pid $p, utilisateur $u, $((rss / 1024)) Mio de mémoire, commande $cmd"
echo "PID vu dans le conteneur : $(m top demo-boutique pid | awk 'NR==2{print $1}')"

titre "4. Les limites sont des cgroups"
m run --rm --memory 64m --cpus 0.5 "$ALPINE" sh -c \
	'echo "memory.max = $(cat /sys/fs/cgroup/memory.max) octets ($(($(cat /sys/fs/cgroup/memory.max) / 1048576)) Mio)"; echo "cpu.max    = $(cat /sys/fs/cgroup/cpu.max) (quota et période en µs : un demi-processeur)"'

titre "5. Taille des images"
m pull -q docker.io/library/golang:1.27 >/dev/null
for i in "$BOUTIQUE" "$ALPINE" "$PG18" docker.io/library/golang:1.27; do
	printf '%-36s %6d Mo\n' "$i" "$(($(m image inspect --format '{{.Size}}' "$i") / 1000000))"
done

titre "6. Démarrage de l'API boutique (de « run » à la première réponse HTTP)"
mesures=()
for essai in 1 2 3 4 5; do
	m rm -f demo-boutique >/dev/null
	debut=$(date +%s%N)
	m run -d --name demo-boutique -p "$PORT:8080" -e PGHOST=127.0.0.1 "$BOUTIQUE" >/dev/null
	until curl -s -o /dev/null "localhost:$PORT/healthz"; do sleep 0.01; done
	ms=$((($(date +%s%N) - debut) / 1000000))
	mesures+=("$ms")
	echo "essai $essai : $ms ms"
done
mediane=$(printf '%s\n' "${mesures[@]}" | sort -n | sed -n 3p)
echo "médiane : $mediane ms (image déjà présente sur la machine)"
