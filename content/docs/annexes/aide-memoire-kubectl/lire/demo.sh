#!/usr/bin/env bash
# Annexe B.1 : lire le cluster, les commandes de l'aide-mémoire.
#   make labo-complet && ./demo.sh
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin. Durée : environ 1 minute.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap efface EXIT
boutique

titre "1. Ce qui tourne"
montre 8 kubectl get deploy,svc -n boutique
montre 6 kubectl get pods -n boutique -l app=boutique \
	-o custom-columns=NOM:.metadata.name,ÉTAT:.status.phase,NŒUD:.spec.nodeName
titre "2. Le détail d'un objet"
montre 8 kubectl describe deploy boutique -n boutique \| sed -n "'/^Replicas/,/^Pod Template/p'"
montre 6 kubectl get deploy boutique -n boutique -o jsonpath="'{.spec.template.spec.containers[0].image}{\"\n\"}'"
titre "3. Les journaux"
montre 4 kubectl logs -l app=boutique -n boutique --prefix --tail=1 \
	\| grep -o "'^\[[^]]*\]\|\"msg\":\"[^\"]*\"'" \| paste -d "' '" - -
montre 2 kubectl logs -l app=boutique -n boutique --since=5m \| grep -c "'\"code\":200'"
titre "4. Les événements, la consommation"
montre 5 kubectl get events -n boutique --sort-by=.lastTimestamp \
	-o custom-columns=RAISON:.reason,OBJET:.involvedObject.name \| tail -4
until [ "$(kubectl top pods -n boutique -l app=boutique --no-headers 2>/dev/null | wc -l)" = 2 ]; do sleep 5; done
montre 6 kubectl top pods -n boutique --sort-by=memory
titre "5. La documentation, sans quitter le terminal"
montre 7 kubectl explain deploy.spec.replicas \| grep -v "'^$'"
