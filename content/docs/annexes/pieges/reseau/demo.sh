#!/usr/bin/env bash
# Annexe D.3 : les pièges du réseau et du cycle de vie.
#   make labo-complet && ./demo.sh
#
# 1. Une faute dans le sélecteur : un Service sans personne derrière.
# 2. Le mauvais targetPort : des adresses, mais la connexion est refusée.
# 3. Un pod sans contrôleur : supprimé, il ne revient pas.
# 4. Un PID 1 qui ignore SIGTERM : 30 s pour s'arrêter.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée l'espace de noms pieges,
# supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap efface EXIT
neuf
k apply -f vitrine.yaml >/dev/null
k rollout status deploy/vitrine --timeout=120s >/dev/null
k wait --for=condition=Ready pod/client --timeout=120s >/dev/null
# le temps que le Service soit programmé sur les nœuds
until k exec client -- wget -qO- -T 2 vitrine >/dev/null 2>&1; do sleep 1; done
adresses() {
	kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name="$1" \
		-o jsonpath='{range .items[*].endpoints[*]}{.addresses[0]} {end}'
}

titre "1. Une faute dans le sélecteur"
montre 2 kubectl exec -n pieges client -- wget -qO- -T 3 vitrine
echo "  adresses derrière vitrine-faute : [$(adresses vitrine-faute)]"
montre 3 kubectl exec -n pieges client -- wget -qO- -T 3 vitrine-faute

titre "2. Le mauvais targetPort"
echo "  adresses derrière vitrine-port : [$(adresses vitrine-port)]"
montre 3 kubectl exec -n pieges client -- wget -qO- -T 3 vitrine-port

titre "3. Un pod sans contrôleur"
montre 2 kubectl delete pod client -n pieges
p=$(k get pods -l app=vitrine -o jsonpath='{.items[0].metadata.name}')
montre 2 kubectl delete pod "$p" -n pieges
k rollout status deploy/vitrine --timeout=120s >/dev/null
montre 4 kubectl get pods -n pieges
echo "  client n'est pas revenu ; la vitrine a de nouveau 2 copies"

titre "4. Un PID 1 qui ignore SIGTERM"
k apply -f arret.yaml >/dev/null
k wait --for=condition=Ready pod/sourd pod/poli --timeout=120s >/dev/null
for p in sourd poli; do
	debut=$(date +%s)
	k delete pod "$p" >/dev/null
	echo "  kubectl delete pod $p : $(($(date +%s) - debut)) s"
done
