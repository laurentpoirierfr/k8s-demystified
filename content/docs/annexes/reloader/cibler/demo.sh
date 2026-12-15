#!/usr/bin/env bash
# Annexe G.2 : choisir ce qui redémarre, et ce que voient les clients.
#   make labo-complet && ./demo.sh
#
# 1. auto : seuls comptent les ConfigMaps et Secrets que le pod utilise ;
#    un ConfigMap promotions, que personne n'utilise, change sans effet.
# 2. reload : la vitrine suit promotions par son nom, sans l'utiliser.
# 3. Pendant un redémarrage : un client interroge la boutique toutes les
#    0,1 s, et compte les réponses.
# 4. Une configuration fausse (PGHOST) : Reloader redémarre quand même ;
#    les nouveaux pods ne sont jamais prêts, les anciens servent toujours.
#
# Labo complet (KUBECONFIG_LABO) ; installe la boutique dans l'espace de
# noms boutique, supprimé à la fin. Durée : environ 4 minutes.
set -euo pipefail
cd "$(dirname "$0")"
source ../commun.sh

# trafic SECONDES : un client interroge la boutique toutes les 0,1 s ;
# rend le nombre de réponses par code
trafic() {
	kubectl -n "$NS" exec client -- sh -c "fin=\$((\$(date +%s) + $1))
		while [ \$(date +%s) -lt \$fin ]; do
			curl -s -o /dev/null -m 2 -w '%{http_code}\n' boutique:8080/produits
			sleep 0.1
		done" | sort | uniq -c | awk '{printf "  %s × %s\n", $1, $2}'
}

../reloader.sh >/dev/null
boutique_iii1
kubectl -n "$NS" run client --image=docker.io/curlimages/curl:8.17.0 -- sleep infinity >/dev/null
kubectl -n "$NS" wait --for=condition=Ready pod/client --timeout=300s >/dev/null
kubectl -n "$NS" create configmap promotions --from-literal=code=NOEL10 >/dev/null
kubectl -n "$NS" annotate deploy boutique reloader.stakater.com/auto=true >/dev/null

titre "1. auto : ce que le pod utilise"
echo "  boutique : reloader.stakater.com/auto=true ; révision $(revision boutique)"
montre kubectl -n boutique patch configmap promotions --type=merge -p "'"'{"data":{"code":"NOEL20"}}'"'"
sleep 20
echo "  20 s plus tard : révision de la boutique $(revision boutique)"

titre "2. reload : un ConfigMap nommé"
montre kubectl -n boutique annotate deploy vitrine configmap.reloader.stakater.com/reload=promotions
sleep 5
montre kubectl -n boutique patch configmap promotions --type=merge -p "'"'{"data":{"code":"NOEL30"}}'"'"
until [ "$(revision vitrine)" != 1 ]; do sleep 1; done
sleep 5
echo "  vitrine : révision $(revision vitrine) ; boutique : révision $(revision boutique)"
journal_reloader 1

titre "3. Pendant un redémarrage"
echo "  40 s de requêtes ; DELAI_ARRET change au bout de 5 s"
(sleep 5; change DELAI_ARRET 6s) &
trafic 40
wait
echo "  boutique : révision $(revision boutique)"

titre "4. Une configuration fausse"
change PGHOST introuvable
echo "  PGHOST passe à « introuvable » dans le ConfigMap"
until [ "$(revision boutique)" = 3 ]; do sleep 1; done
echo "  Reloader : révision $(revision boutique) ; 40 s de requêtes"
trafic 40
pods boutique
montre kubectl -n boutique get deploy boutique
change PGHOST postgres
echo "  PGHOST revient à « postgres »"
kubectl -n "$NS" rollout status deploy/boutique --timeout=300s >/dev/null
until [ "$(kubectl -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 2 ]; do sleep 1; done
echo "  révision $(revision boutique) :"
pods boutique
