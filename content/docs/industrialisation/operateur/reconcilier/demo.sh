#!/usr/bin/env bash
# Chapitre V.8.2 : la boucle de réconciliation.
#   make labo-complet && ./demo.sh
#
# 1. Déployer l'opérateur : la Boutique devient un ConfigMap, un Deployment
#    et un Service ; la boutique répond.
# 2. Défaire la dérive : 5 copies à la main, un Service supprimé.
# 3. Changer un réglage : l'empreinte change, les pods redémarrent.
# 4. Le statut et les événements : ce que l'opérateur publie.
#
# Labo complet (KUBECONFIG_LABO), image publiée de l'opérateur ; tout est
# supprimé à la fin, CRD comprise. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"
source ../commun.sh

# chrono CMD : attend que CMD réussisse, et dit en combien de millisecondes
chrono() {
	local t0
	t0=$(date +%s%N)
	until eval "$1" >/dev/null 2>&1; do sleep 0.05; done
	echo $((($(date +%s%N) - t0) / 1000000))
}
# nouveau : les lignes du journal apparues depuis le dernier appel
vu=0
nouveau() {
	local j
	j=$(journal)
	printf '%s\n' "$j" | tail -n +$((vu + 1))
	vu=$(printf '%s\n' "$j" | wc -l)
}

base
kubectl apply -f "$CRD" >/dev/null
kubectl wait --for=condition=Established crd/boutiques.demystified.laurentpoirierfr.github.io >/dev/null

titre "1. Déployer l'opérateur"
(cd "$OP" && montre kubectl apply -f config/rbac/ -f config/deploiement/)
kubectl -n boutique-operateur rollout status deploy/boutique-operateur --timeout=300s >/dev/null
montre kubectl -n boutique-operateur get pods
(cd "$OP" && montre kubectl apply -f config/exemples/boutique.yaml)
t0=$SECONDS
prete
echo "  Boutique prête en $((SECONDS - t0)) s"
montre kubectl -n boutique get boutiques
echo "  les objets créés :"
objets
echo "  le journal de l'opérateur :"
nouveau
montre kubectl -n boutique exec client -- curl -s boutique/produits/1
echo

titre "2. Défaire la dérive"
montre kubectl -n boutique scale deployment/boutique --replicas=5
echo "  replicas revenu à 2 en $(chrono '[ "$(kubectl -n boutique get deploy boutique -o jsonpath={.spec.replicas})" = 2 ]') ms"
montre kubectl -n boutique delete service boutique
echo "  Service recréé en $(chrono 'kubectl -n boutique get service boutique') ms"
sleep 2
echo "  le journal de l'opérateur :"
nouveau

titre "3. Changer un réglage"
avant=$(kubectl -n boutique get deploy boutique -o jsonpath='{.spec.template.metadata.annotations}' |
	python3 -c 'import json, sys; print(list(json.load(sys.stdin).values())[0])')
montre kubectl -n boutique patch boutique boutique --type=merge -p "'"'{"spec":{"reglages":{"LOG_LEVEL":"debug"}}}'"'"
sleep 2
apres=$(kubectl -n boutique get deploy boutique -o jsonpath='{.spec.template.metadata.annotations}' |
	python3 -c 'import json, sys; print(list(json.load(sys.stdin).values())[0])')
echo "  empreinte des réglages : $avant → $apres"
kubectl -n boutique rollout status deploy/boutique --timeout=300s >/dev/null
montre kubectl -n boutique get replicasets -l app.kubernetes.io/name=boutique

titre "4. Le statut et les événements"
prete
montre kubectl -n boutique get boutique boutique -o jsonpath="'{.status}'" \| python3 -m json.tool --no-ensure-ascii
montre kubectl -n boutique get events \
	--field-selector involvedObject.kind=Boutique --sort-by=.firstTimestamp \
	-o custom-columns=RAISON:.reason,FOIS:.count,MESSAGE:.message
