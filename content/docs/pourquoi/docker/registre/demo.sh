#!/usr/bin/env bash
# Chapitre I.2.3 : publier et récupérer une image.
#   ./demo.sh                 (podman, ou docker : MOTEUR=docker ./demo.sh)
#
# 1. L'image publiée par la CI sur GHCR : téléchargement sans compte,
#    plateformes, empreinte (digest), version.
# 2. Un registre local : pousser, lister, récupérer.
# 3. Un tag peut changer de cible, une empreinte jamais.
#
# Nécessite un accès à ghcr.io. Tout ce qui est créé est supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)

MOTEUR=${MOTEUR:-$(command -v podman || command -v docker)}
m() { "$MOTEUR" "$@"; }
TLS=()
[[ "$(basename "$MOTEUR")" == podman ]] && TLS=(--tls-verify=false) # registre local en HTTP
PUBLIEE=ghcr.io/laurentpoirierfr/boutique:0.1.0
REGISTRE=localhost:5005
PORT=18092

nettoie() {
	m rm -f r-registre r-boutique >/dev/null 2>&1 || true
	m rmi -f "$PUBLIEE" "$REGISTRE/boutique:0.1.0" localhost/boutique-demo:v1 localhost/boutique-demo:v2 >/dev/null 2>&1 || true
}
trap nettoie EXIT
nettoie
titre() { printf '\n== %s\n' "$1"; }
court() { echo "${1:0:19}…"; } # sha256: et 12 caractères

# version : lance l'image et demande à l'API quelle version elle est
version() {
	m rm -f r-boutique >/dev/null 2>&1 || true
	m run -d --name r-boutique -p "$PORT:8080" -e PGHOST=127.0.0.1 "$1" >/dev/null
	until curl -s -o /dev/null "localhost:$PORT/"; do sleep 0.1; done
	curl -s "localhost:$PORT/" | sed -E 's/.*"version":"([^"]*)".*/\1/'
	m rm -f r-boutique >/dev/null
}

echo "Moteur : $(m --version)"

titre "1. L'image publiée par la CI"
m logout ghcr.io >/dev/null 2>&1 || true # sans compte : l'image est publique
m pull -q "$PUBLIEE" >/dev/null
echo "image       : $PUBLIEE"
echo "plateformes : $(m manifest inspect "$PUBLIEE" | python3 -c 'import json,sys; print(", ".join(sorted({x["platform"]["os"]+"/"+x["platform"]["architecture"] for x in json.load(sys.stdin)["manifests"] if x["platform"]["architecture"] != "unknown"})))')"
# Empreinte de l'index (la liste des plateformes), lue sur l'API du registre
jeton=$(curl -s "https://ghcr.io/token?scope=repository:laurentpoirierfr/boutique:pull" |
	python3 -c 'import json,sys; print(json.load(sys.stdin)["token"])')
index=$(curl -sI -H "Authorization: Bearer $jeton" -H 'Accept: application/vnd.oci.image.index.v1+json' \
	https://ghcr.io/v2/laurentpoirierfr/boutique/manifests/0.1.0 | tr -d '\r' |
	awk -F': ' 'tolower($1)=="docker-content-digest"{print $2}')
echo "empreinte de l'index (toutes plateformes) : $(court "$index")"
echo "empreinte de l'image $(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/') téléchargée    : $(court "$(m image inspect --format '{{.Digest}}' "$PUBLIEE")")"
echo "version     : $(version "$PUBLIEE")"

titre "2. Un registre local"
m pull -q docker.io/library/registry:3 >/dev/null
m run -d --name r-registre -p 5005:5000 docker.io/library/registry:3 >/dev/null
until curl -sf "http://$REGISTRE/v2/" >/dev/null; do sleep 0.2; done
m build -q --build-arg VERSION=1.0.0 -t localhost/boutique-demo:v1 "$racine/exemples/boutique" >/dev/null
m build -q --build-arg VERSION=2.0.0 -t localhost/boutique-demo:v2 "$racine/exemples/boutique" >/dev/null
m tag localhost/boutique-demo:v1 "$REGISTRE/boutique:0.1.0"
m push -q "${TLS[@]}" "$REGISTRE/boutique:0.1.0"
echo "catalogue   : $(curl -s "http://$REGISTRE/v2/_catalog")"
echo "tags        : $(curl -s "http://$REGISTRE/v2/boutique/tags/list")"
d1=$(curl -sI -H 'Accept: application/vnd.oci.image.manifest.v1+json' -H 'Accept: application/vnd.docker.distribution.manifest.v2+json' \
	"http://$REGISTRE/v2/boutique/manifests/0.1.0" | tr -d '\r' | awk -F': ' 'tolower($1)=="docker-content-digest"{print $2}')
echo "empreinte   : $(court "$d1")"

titre "3. On repousse une autre image sous le même tag"
m tag localhost/boutique-demo:v2 "$REGISTRE/boutique:0.1.0"
m push -q "${TLS[@]}" "$REGISTRE/boutique:0.1.0"
d2=$(curl -sI -H 'Accept: application/vnd.oci.image.manifest.v1+json' -H 'Accept: application/vnd.docker.distribution.manifest.v2+json' \
	"http://$REGISTRE/v2/boutique/manifests/0.1.0" | tr -d '\r' | awk -F': ' 'tolower($1)=="docker-content-digest"{print $2}')
echo "empreinte du tag 0.1.0, avant : $(court "$d1")"
echo "empreinte du tag 0.1.0, après : $(court "$d2")"
m rmi -f "$REGISTRE/boutique:0.1.0" localhost/boutique-demo:v1 localhost/boutique-demo:v2 >/dev/null
m pull -q "${TLS[@]}" "$REGISTRE/boutique:0.1.0" >/dev/null
echo "pull par tag      $REGISTRE/boutique:0.1.0 → version $(version "$REGISTRE/boutique:0.1.0")"
m pull -q "${TLS[@]}" "$REGISTRE/boutique@$d1" >/dev/null
echo "pull par empreinte $REGISTRE/boutique@$(court "$d1") → version $(version "$REGISTRE/boutique@$d1")"
