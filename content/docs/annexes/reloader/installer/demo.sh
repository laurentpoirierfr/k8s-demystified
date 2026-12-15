#!/usr/bin/env bash
# Annexe G.1 : installer Reloader, et redémarrer la boutique quand sa
# configuration change.
#   make labo-complet && ./demo.sh
#
# 1. Reloader, installé par sa charte Helm (../reloader.sh).
# 2. Sans Reloader : la boutique du III.1 ; DELAI_ARRET change dans le
#    ConfigMap ; une minute plus tard, les pods ont toujours l'ancienne valeur.
# 3. Une annotation, et la même modification redémarre les pods : en
#    combien de temps, et ce que Reloader a changé dans le Deployment.
#
# Labo complet (KUBECONFIG_LABO) ; installe la boutique dans l'espace de
# noms boutique, supprimé à la fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"
source ../commun.sh

titre "1. Installer Reloader"
montre ../reloader.sh
montre kubectl -n reloader get deploy

titre "2. Sans Reloader"
boutique_iii1
echo "  DELAI_ARRET vu par la vitrine : $(delai) ; révision de la boutique : $(revision boutique)"
montre kubectl -n boutique patch configmap boutique-config --type=merge -p "'"'{"data":{"DELAI_ARRET":"10s"}}'"'"
sleep 60
echo "  60 s plus tard : DELAI_ARRET vu par la vitrine : $(delai) ; révision : $(revision boutique)"
pods boutique

titre "3. Avec l'annotation de Reloader"
montre kubectl -n boutique annotate deploy boutique vitrine reloader.stakater.com/auto=true
sleep 5
debut=$(date +%s)
change DELAI_ARRET 20s
echo "  DELAI_ARRET passe à 20s dans le ConfigMap"
until [ "$(revision boutique)" != 1 ]; do sleep 1; done
echo "  nouvelle révision de la boutique au bout de $(($(date +%s) - debut)) s"
kubectl -n "$NS" rollout status deploy/boutique --timeout=300s >/dev/null
kubectl -n "$NS" rollout status deploy/vitrine --timeout=300s >/dev/null
echo "  les deux Deployments à jour au bout de $(($(date +%s) - debut)) s"
echo "  DELAI_ARRET vu par la vitrine : $(delai) ; révision de la boutique : $(revision boutique)"
until [ "$(kubectl -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 2 ]; do sleep 1; done
pods boutique
echo "ce que Reloader a ajouté au Deployment :"
montre kubectl -n boutique get deploy boutique -o yaml \| grep -A1 STAKATER
echo "le journal de Reloader :"
journal_reloader 2
