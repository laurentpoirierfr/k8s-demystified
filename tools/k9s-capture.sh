#!/usr/bin/env bash
# Capture d'écran de k9s, en SVG, pour le livre.
#   tools/k9s-capture.sh sortie.svg "titre" [touches] -- [options de k9s]
# Exemples :
#   tools/k9s-capture.sh pods.svg "Les pods" -- -n boutique -c pods
#   tools/k9s-capture.sh deploy.svg "Les Deployments" ':deploy\r' -- -n boutique
#
# k9s tourne dans un pseudo-terminal (script) de COLONNES x LIGNES, en lecture
# seule ; les touches sont envoyées après ATTENTE secondes, puis l'écran est
# figé DUREE secondes plus tard et dessiné par capture-terminal.py.
set -euo pipefail
ici=$(cd "$(dirname "$0")" && pwd)

sortie=${1:?usage : k9s-capture.sh sortie.svg titre [touches] -- [options k9s]}
titre=${2:?titre manquant}
shift 2
touches=""
if [ "${1:-}" != "--" ] && [ $# -gt 0 ]; then touches=$1; shift; fi
[ "${1:-}" = "--" ] && shift

COLONNES=${COLONNES:-130}
LIGNES=${LIGNES:-30}
ATTENTE=${ATTENTE:-4}
DUREE=${DUREE:-4}
CTX=${CTX:-k8s-demystified}

brut=$(mktemp)
trap 'rm -f "$brut"' EXIT
{
	sleep "$ATTENTE"
	[ -n "$touches" ] && printf "$touches"
	sleep "$DUREE"
} | timeout $((ATTENTE + DUREE + 2)) script -qfc \
	"stty cols $COLONNES rows $LIGNES; k9s --context $CTX --readonly --logoless $*" "$brut" >/dev/null 2>&1 || true
python3 "$ici/capture-terminal.py" "$brut" "$sortie" "$COLONNES" "$LIGNES" "$titre"
echo "$sortie"
