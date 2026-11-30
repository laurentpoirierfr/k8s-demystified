#!/usr/bin/env bash
# Chapitre I.2.1 : de quoi est faite l'image de la boutique.
#   ./demo.sh                 (podman, ou docker : MOTEUR=docker ./demo.sh)
#
# 1. Construction complète, sans cache : durée et couches de l'image.
# 2. Reconstruction sans rien changer : tout vient du cache.
# 3. Une ligne de Go modifiée : seules les étapes après « COPY *.go » repartent.
# 4. Une étape ou deux : taille et contenu de l'image livrée.
#
# Les images de base sont supposées déjà téléchargées (premier lancement :
# compter le téléchargement en plus). Le code est copié dans un dossier
# temporaire : le dépôt n'est pas modifié.
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)

MOTEUR=${MOTEUR:-$(command -v podman || command -v docker)}
m() { "$MOTEUR" "$@"; }
IMG=localhost/boutique-demo:i2
SIMPLE=localhost/boutique-demo:simple

src=$(mktemp -d)
trap 'rm -rf "$src"; m rmi -f "$IMG" "$SIMPLE" >/dev/null 2>&1 || true' EXIT
cp "$racine"/exemples/boutique/{Dockerfile,go.mod,go.sum,*.go,schema.sql} "$src"/
m pull -q docker.io/library/golang:1.27 >/dev/null
m pull -q gcr.io/distroless/static-debian12:nonroot >/dev/null

# construit IMG et affiche la durée et le nombre d'étapes reprises du cache
construit() {
	local journal debut
	journal=$(mktemp)
	debut=$(date +%s%N)
	m build "$@" -t "$IMG" "$src" >"$journal" 2>&1
	awk -v d="$debut" -v f="$(date +%s%N)" -v c="$(grep -cE 'Using cache|CACHED' "$journal" || true)" \
		'BEGIN { printf "durée : %.1f s, étapes reprises du cache : %d\n", (f - d) / 1e9, c }'
	rm -f "$journal"
}
titre() { printf '\n== %s\n' "$1"; }

echo "Moteur : $(m --version)"

titre "1. Construction complète (--no-cache)"
construit --no-cache
echo
echo "Couches de l'image livrée (de la plus récente à la plus ancienne) :"
m history --format '{{.Size}}\t{{.CreatedBy}}' "$IMG" |
	sed -E 's#/bin/sh -c ##; s#\|[0-9]+ ##' | cut -c1-90

titre "2. Reconstruction, rien n'a changé"
construit

titre "3. Une ligne de main.go modifiée"
echo '// modification de démonstration' >>"$src/main.go"
construit

titre "4. Image à une étape ou à deux étapes"
m build -q -f Dockerfile.simple -t "$SIMPLE" "$src" >/dev/null
printf '%-16s %8s  %s\n' "image" "taille" "contenu"
for i in "$SIMPLE" "$IMG"; do
	if [[ "$i" == "$SIMPLE" ]]; then nom="une étape"; else nom="deux étapes"; fi
	taille=$(($(m image inspect --format '{{.Size}}' "$i") / 1000000))
	go=$(m run --rm --entrypoint /usr/local/go/bin/go "$i" version 2>/dev/null | cut -d' ' -f3 || true)
	shell=$(m run --rm --entrypoint /bin/sh "$i" -c 'echo oui' 2>/dev/null || echo non)
	code=$(m run --rm --entrypoint /bin/sh "$i" -c 'test -f /src/main.go && echo oui' 2>/dev/null || echo non)
	printf '%-17s %5d Mo  Go : %-8s shell : %-3s source : %s\n' "$nom" "$taille" "${go:-absent}" "$shell" "$code"
done
