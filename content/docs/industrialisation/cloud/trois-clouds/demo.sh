#!/usr/bin/env bash
# Chapitre V.4.2 : la même boutique décrite pour EKS, AKS et GKE, appliquée
# au labo : ce que l'API accepte, et ce que seul le cloud sait faire.
#   make labo-complet && ./demo.sh
#
# 1. Appliquer les trois descriptions : l'API les accepte.
# 2. Le stockage : aucun pilote CSI de cloud ne répond.
# 3. LoadBalancer et Ingress : MetalLB répond, pas les contrôleurs du cloud.
# 4. L'identité des pods : rien n'est injecté.
#
# Aucun cloud n'est appelé, aucun identifiant n'est lu : les rôles et
# comptes des annotations sont fictifs. Crée l'espace de noms nuage et trois
# StorageClasses, supprimés à la fin. Durée : environ 30 secondes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
nettoie() {
	kubectl delete ns nuage --ignore-not-found --wait="${1:-false}" >/dev/null
	kubectl delete storageclass gp3 managed-csi-premium standard-rwo \
		--ignore-not-found >/dev/null
}
trap nettoie EXIT
nettoie true
nuages="eks aks gke"

titre "1. Appliquer les trois descriptions"
kubectl create namespace nuage >/dev/null
for n in $nuages; do
	echo "\$ kubectl apply -f $n.yaml"
	kubectl apply -f "$n.yaml" | sed 's/^/  /'
done
sleep 20

titre "2. Le stockage"
kubectl get storageclass gp3 managed-csi-premium standard-rwo \
	-o custom-columns='CLASSE:.metadata.name,PILOTE:.provisioner' | sed 's/^/  /'
kubectl -n nuage get pvc,pods -o custom-columns='OBJET:.metadata.name,ÉTAT:.status.phase' \
	| sed 's/^/  /'
for n in $nuages; do
	kubectl -n nuage get events --field-selector "involvedObject.name=donnees-$n" \
		-o jsonpath='{range .items[*]}{.reason}{"\t"}{.message}{"\n"}{end}' |
		grep ExternalProvisioning | tail -1 | cut -f2 |
		sed -E "s/.*external provisioner \"?'?([^\"']+).*/  donnees-$n : attend le pilote \1/"
done

titre "3. LoadBalancer et Ingress"
kubectl -n nuage get services \
	-o custom-columns='SERVICE:.metadata.name,ADRESSE:.status.loadBalancer.ingress[0].ip' \
	| sed 's/^/  /'
kubectl -n nuage get ingress \
	-o custom-columns='INGRESS:.metadata.name,CLASSE:.spec.ingressClassName,ADRESSE:.status.loadBalancer.ingress[0].ip' \
	| sed 's/^/  /'
echo "  classes d'Ingress du labo : $(kubectl get ingressclass -o name | sed 's|.*/||' | paste -sd ' ')"

titre "4. L'identité des pods"
for n in $nuages; do
	kubectl -n nuage get pod "boutique-$n" -o json | NOM=boutique-$n python3 -c '
import json, os, sys
p = json.load(sys.stdin)["spec"]
env = ", ".join(e["name"] for e in p["containers"][0].get("env", [])) or "aucune"
vol = ", ".join(v["name"] for v in p["volumes"] if v["name"] != "donnees")
print("  " + os.environ["NOM"] + " : variables " + env + " ; volumes " + vol)'
done
