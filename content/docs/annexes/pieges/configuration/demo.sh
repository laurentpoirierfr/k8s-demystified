#!/usr/bin/env bash
# Annexe D.1 : les pièges de la configuration et des images.
#   make labo-complet && ./demo.sh
#
# 1. Un Secret n'est pas chiffré.
# 2. Une ConfigMap changée : la variable ne bouge pas, le fichier si.
# 3. YAML : yes et 1.10 ne sont pas des textes.
# 4. Une image sans tag : latest, téléchargée à chaque démarrage.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée l'espace de noms pieges,
# supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap efface EXIT
neuf

titre "1. Un Secret n'est pas chiffré"
k apply -f secret.yaml >/dev/null
montre 2 kubectl get secret paiement -n pieges -o jsonpath="'{.data.cle-api}'" \; echo
montre 2 kubectl get secret paiement -n pieges -o jsonpath="'{.data.cle-api}'" \| base64 -d \; echo

titre "2. Une ConfigMap changée"
k apply -f reglages.yaml >/dev/null
k wait --for=condition=Ready pod/vitrine --timeout=120s >/dev/null
montre 2 kubectl patch configmap reglages -n pieges -p "'{\"data\":{\"DEVISE\":\"USD\"}}'"
debut=$(date +%s)
until [ "$(k exec vitrine -- cat /reglages/DEVISE)" = USD ]; do sleep 1; done
echo "  le fichier /reglages/DEVISE passe à USD en $(($(date +%s) - debut)) s"
montre 2 kubectl exec vitrine -n pieges -- cat /reglages/DEVISE \; echo
montre 2 kubectl exec vitrine -n pieges -- printenv DEVISE

titre "3. YAML : yes et 1.10"
montre 6 kubectl apply -f yaml-piege.yaml
echo "avec yes entre guillemets, c'est le tour de 1.10 :"
sed -e 's/: yes /: "yes"/' yaml-piege.yaml >options.yaml
montre 4 kubectl apply -f options.yaml
echo "les deux entre guillemets :"
sed -i -e 's/: 1.10 /: "1.10"/' options.yaml
montre 2 kubectl apply -f options.yaml
montre 2 kubectl get configmap options -n pieges -o jsonpath="'{.data}'" \; echo
rm -f options.yaml

titre "4. Une image sans tag"
k run court --image=busybox --restart=Never -- sleep infinity >/dev/null
k run fige --image="$BUSYBOX" --restart=Never -- sleep infinity >/dev/null
k wait --for=condition=Ready pod/court pod/fige --timeout=120s >/dev/null
montre 4 kubectl get pods court fige -n pieges -o \
	custom-columns="'POD:.metadata.name,IMAGE:.spec.containers[0].image,PULL:.spec.containers[0].imagePullPolicy'"
montre 2 kubectl get pod court -n pieges -o jsonpath="'{.status.containerStatuses[0].imageID}'" \| cut -c1-72 \; echo
