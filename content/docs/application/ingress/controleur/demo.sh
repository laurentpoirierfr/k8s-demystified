#!/usr/bin/env bash
# Chapitre III.3.1 : une adresse pour plusieurs applications.
#   make labo-complet && ./demo.sh
#
# 1. La boutique exposée seule, par un Service LoadBalancer.
# 2. Traefik et un Ingress : deux applications derrière une seule adresse,
#    choisies par le nom demandé (Host) et par le chemin.
# 3. Ce que l'application reçoit, vu par la vitrine (whoami).
#
# Les requêtes partent du poste, comme celles d'un client : le DNS du labo
# (192.168.56.20) donne l'adresse, curl --resolve s'en sert, sans dépendre
# de la configuration DNS du poste. Installe Traefik s'il manque
# (../traefik.sh) et la boutique dans l'espace de noms boutique, supprimé à
# la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
DNS_LABO=192.168.56.20
NS=boutique
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT
adresse() { dig +short "$1" @"$DNS_LABO" | head -1; }
# requête HTTP vers un nom du labo, résolu par le DNS du labo
http() {
	local nom=$1 chemin=${2:-/}
	curl -s --max-time 5 --resolve "$nom:80:$(adresse "$nom")" "http://$nom$chemin"
}
# le code HTTP d'une requête à une adresse, avec un nom (Host) quelconque
code() { curl -s -o /dev/null --max-time 5 -w '%{http_code}' -H "Host: $2" "http://$1/"; }
pool() {
	k get svc -A -o jsonpath='{range .items[*]}{.status.loadBalancer.ingress[0].ip}{"\n"}{end}' | grep -c .
}

efface
KUBECONFIG_LABO=$KUBECONFIG_LABO ../traefik.sh 2>&1 | grep -v x-kubernetes-list-type
# l'espace de noms d'abord, et son compte de service : un pod créé avant
# que le compte default existe est refusé
k create namespace boutique --save-config >/dev/null
until k -n boutique get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k apply -f ../../stockage/volume/boutique.yaml -f ../../stockage/volume/postgres-sans-volume.yaml \
	-f vitrine.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment --all --timeout=300s >/dev/null

titre "1. Un Service LoadBalancer"
avant=$(pool)
k apply -f boutique-lb.yaml >/dev/null
until ip=$(k -n "$NS" get svc boutique-directe -o jsonpath='{.status.loadBalancer.ingress[0].ip}') && [ -n "$ip" ]; do sleep 1; done
echo "boutique-directe : $ip (adresses MetalLB en service : $avant, puis $(pool))"
sleep 2
echo "curl http://$ip/"
echo "  $(curl -s --max-time 5 "http://$ip/")"
echo "même adresse, Host: n-importe-quoi.example -> HTTP $(code "$ip" n-importe-quoi.example)"
k -n "$NS" delete svc boutique-directe >/dev/null

titre "2. Traefik et un Ingress"
k apply -f ingress.yaml >/dev/null
until [ -n "$(k -n "$NS" get ingress boutique -o jsonpath='{.status.loadBalancer.ingress[0].ip}')" ]; do sleep 1; done
k -n "$NS" get ingress boutique -o custom-columns='INGRESS:.metadata.name,CLASSE:.spec.ingressClassName,ADRESSE:.status.loadBalancer.ingress[0].ip' | sed 's/^/  /'
for n in boutique.lab.internal vitrine.lab.internal; do
	echo "DNS du labo : $n -> $(adresse "$n")"
done
sleep 2
echo "http://boutique.lab.internal/"
echo "  $(http boutique.lab.internal /)"
echo "http://boutique.lab.internal/qui et http://vitrine.lab.internal/ :"
echo "  $(http boutique.lab.internal /qui | grep '^Hostname') ; $(http vitrine.lab.internal / | grep '^Hostname')"
ip=$(adresse boutique.lab.internal)
echo "même adresse $ip, Host: n-importe-quoi.example -> HTTP $(code "$ip" n-importe-quoi.example)"

titre "3. Ce que reçoit l'application"
echo "http://vitrine.lab.internal/ (whoami renvoie la requête reçue) :"
http vitrine.lab.internal / | grep -E '^(Hostname|RemoteAddr|GET|Host|X-Forwarded|X-Real)' | sed 's/^/  /'
echo "le poste qui a fait la requête : $(ip -4 -o addr show | awk '/192\.168\.56\./ {print $4}' | cut -d/ -f1)"
