#!/usr/bin/env bash
# Annexe E.2 : la console web de rusternetes, la boutique en marche.
#   make labo-rusternetes && ./demo.sh
#
# Installe la boutique dans rusternetes, lui envoie quelques requêtes, puis
# capture huit vues de la console (labo/rusternetes/captures.sh : Chrome sans
# interface, 1600 × 1000) dans ce dossier. La boutique est supprimée à la
# fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap efface EXIT
boutique
for _ in $(seq 30); do
	kubectl -n "$NS" exec client -- curl -s -o /dev/null boutique/produits
done
sleep 30   # que la console ait des métriques et des événements à montrer

titre "1. Ce que montre la console"
echo "  pods : $(kubectl get pods -A --no-headers | wc -l)," \
	"Services : $(kubectl get svc -A --no-headers | wc -l)," \
	"types d'objets : $(kubectl api-resources --no-headers | wc -l)"

titre "2. Les captures"
"$RACINE/labo/rusternetes/captures.sh" . overview topology workloads networking \
	storage nodes events explore | sed 's|^\./|  |'
