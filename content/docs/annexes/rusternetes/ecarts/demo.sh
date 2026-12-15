#!/usr/bin/env bash
# Annexe E.3 : ce qui diffère de Kubernetes, dans rusternetes tel qu'il est
# lancé par labo/rusternetes.sh (mode tout-en-un, réglages par défaut).
#   make labo-rusternetes && make labo-complet && ./demo.sh
#
# 1. Ce que kubectl affiche : les colonnes viennent du serveur.
# 2. La sécurité par défaut : authentification coupée.
# 3. Une NetworkPolicy « tout refuser ».
# 4. Les sondes : une copie bloquée par /panne.
#
# Installe la boutique dans rusternetes (espace de noms boutique), supprimée
# à la fin ; ne fait que lire le labo complet. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap efface EXIT
boutique

titre "1. Ce que kubectl affiche"
echo "labo complet :"
montre 3 kubectl --kubeconfig "~/.kube/config-k8s-lab" get nodes \| head -2
echo "rusternetes :"
montre 3 kubectl get nodes
montre 3 kubectl get deploy -n boutique
montre 3 kubectl get deploy -n boutique -o custom-columns=NOM:.metadata.name,PRÊTES:.status.readyReplicas

titre "2. La sécurité par défaut"
montre 2 kubectl auth can-i delete secrets -n boutique --as=system:serviceaccount:boutique:default
ip=$(sed -n 's/^RUSTERNETES_IP=//p' "$RACINE/versions.env")
n=$(curl -s "http://$ip:6443/api/v1/secrets" | python3 -c 'import json,sys; print(len(json.load(sys.stdin)["items"]))')
echo "  sans aucune identité, GET /api/v1/secrets : $n Secrets"
kubectl -n "$NS" exec client -- cat /var/run/secrets/kubernetes.io/serviceaccount/token |
	cut -d. -f1 | python3 -c 'import base64,json,sys; s=sys.stdin.read().strip()
t=json.loads(base64.urlsafe_b64decode(s + "=" * (-len(s) % 4)))
print("  jeton de ServiceAccount d\u2019un pod : " + t["typ"] + ", signé en " + t["alg"])'

titre "3. Une NetworkPolicy « tout refuser »"
montre 2 kubectl apply -f refuse-tout.yaml
sleep 10
montre 2 kubectl exec -n boutique client -- curl -s -m 5 -o /dev/null -w "'%{http_code}\n'" boutique/produits
echo "  (dans le labo complet, chapitre IV.4 : la requête expire)"

titre "4. Les sondes, une copie bloquée"
kubectl delete -f refuse-tout.yaml >/dev/null
p=$(kubectl -n "$NS" get pods -l app=boutique -o jsonpath='{.items[0].metadata.name}')
ip=$(kubectl -n "$NS" get pod "$p" -o jsonpath='{.status.podIP}')
montre 2 kubectl exec -n boutique client -- curl -s -X POST "$ip:8080/panne"
echo
sleep 120
echo "  120 s plus tard (sonde liveness : 3 échecs de 5 s) :"
kubectl -n "$NS" get pod "$p" -o jsonpath='  prête : {.status.containerStatuses[0].ready}, redémarrages : {.status.containerStatuses[0].restartCount}{"\n"}'
kubectl -n "$NS" get endpointslices boutique \
	-o jsonpath='{range .endpoints[*]}  adresse {.addresses[0]} : prête={.conditions.ready}{"\n"}{end}'
