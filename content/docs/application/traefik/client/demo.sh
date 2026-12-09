#!/usr/bin/env bash
# Chapitre III.7.2 : l'adresse du client.
#   make labo-complet && ./demo.sh
#
# La vitrine (whoami) renvoie la requête qu'elle reçoit ; /prive n'est
# ouvert qu'au poste, 192.168.56.1 (middleware ipAllowList).
# 1. Le Service de Traefik en externalTrafficPolicy: Cluster (le défaut).
# 2. Le même en externalTrafficPolicy: Local.
# Le script remet ensuite Traefik dans son état du chapitre III.3.
#
# Les requêtes partent du poste ; le DNS du labo donne l'adresse. Installe
# la vitrine dans l'espace de noms boutique, supprimé à la fin. Durée :
# environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)
# shellcheck source=/dev/null
. "$racine/versions.env"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
DNS_LABO=192.168.56.20
NS=boutique
NOM=vitrine.lab.internal
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
# Traefik tel que l'installe le chapitre III.3 (externalTrafficPolicy: Cluster)
traefik_d_origine() {
	KUBECONFIG_LABO=$KUBECONFIG_LABO ../../ingress/traefik.sh 2>&1 | grep -v x-kubernetes-list-type
}
trap 'traefik_d_origine >/dev/null; efface' EXIT
ip=$(dig +short "$NOM" @"$DNS_LABO" | head -1)
c() { curl -s --max-time 10 --resolve "$NOM:80:$ip" "$@"; }
politique() { k -n traefik get svc traefik -o jsonpath='{.spec.externalTrafficPolicy}'; }
annonce() {
	k -n metallb-system get servicel2statuses -o jsonpath='{range .items[?(@.status.serviceName=="traefik")]}{.status.node}{end}'
}
vu_par_la_vitrine() {
	echo "MetalLB annonce $ip depuis : $(annonce)"
	echo "curl http://$NOM/ : la vitrine reçoit"
	c "http://$NOM/" | tr -d '\r' | grep -E '^(RemoteAddr|X-Forwarded-For|X-Real-Ip):' | sed 's/^/  /'
	echo "curl http://$NOM/prive : $(c -o /dev/null -w '%{http_code}' "http://$NOM/prive")"
}

efface
traefik_d_origine
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k apply -f ../../ingress/controleur/vitrine.yaml -f route.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment/vitrine --timeout=300s >/dev/null
until [ "$(c -o /dev/null -w '%{http_code}' "http://$NOM/")" = 200 ]; do sleep 1; done
echo "le poste : $(ip -4 -o addr show vboxnet0 | awk '{print $4}' | cut -d/ -f1) ; Traefik tourne sur $(k -n traefik get pods -l app.kubernetes.io/name=traefik -o jsonpath='{.items[0].spec.nodeName}') ($(k -n traefik get pods -l app.kubernetes.io/name=traefik -o jsonpath='{.items[0].status.hostIP}'))"

titre "1. externalTrafficPolicy: $(politique)"
vu_par_la_vitrine

titre "2. externalTrafficPolicy: Local"
helm --kubeconfig "$KUBECONFIG_LABO" upgrade traefik oci://ghcr.io/traefik/helm/traefik \
	--version "$TRAEFIK_CHART_VERSION" --namespace traefik --reuse-values \
	--set service.spec.externalTrafficPolicy=Local --wait >/dev/null 2>&1
echo "le Service : $(politique), healthCheckNodePort $(k -n traefik get svc traefik -o jsonpath='{.spec.healthCheckNodePort}')"
until [ "$(annonce)" = "$(k -n traefik get pods -l app.kubernetes.io/name=traefik -o jsonpath='{.items[0].spec.nodeName}')" ]; do sleep 1; done
until [ "$(c -o /dev/null -w '%{http_code}' "http://$NOM/")" = 200 ]; do sleep 1; done
vu_par_la_vitrine
echo "chaque nœud répond-il à la sonde de santé du Service ?"
port=$(k -n traefik get svc traefik -o jsonpath='{.spec.healthCheckNodePort}')
for n in controlplane:192.168.56.10 node01:192.168.56.11 node02:192.168.56.12; do
	echo "  ${n%%:*} : $(curl -s -o /dev/null --max-time 3 -w '%{http_code}' "http://${n#*:}:$port/healthz")"
done
