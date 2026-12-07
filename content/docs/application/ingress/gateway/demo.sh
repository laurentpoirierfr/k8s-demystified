#!/usr/bin/env bash
# Chapitre III.3.3 : la Gateway API.
#   make labo-complet && ./demo.sh
#
# 1. Les classes de passerelle du cluster.
# 2. La passerelle de l'équipe plateforme, et son certificat.
# 3. Les routes de l'équipe boutique : HTTPS, et HTTP redirigé.
# 4. Une route d'un espace de noms non autorisé : refusée.
# 5. Un canari : 10 % du trafic à une seconde version.
#
# Les requêtes partent du poste ; le DNS du labo donne l'adresse. Installe
# Traefik s'il manque (../traefik.sh) ; crée les espaces de noms boutique,
# passerelles et intrus, supprimés à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
DNS_LABO=192.168.56.20
NOM=boutique.lab.internal
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	for ns in boutique passerelles intrus; do
		k delete namespace "$ns" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	done
	for ns in boutique passerelles intrus; do
		until ! k get namespace "$ns" >/dev/null 2>&1; do sleep 1; done
	done
}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; efface' EXIT
ca=$tmp/ca-du-labo.crt
k -n cert-manager get secret lab-ca-secret -o jsonpath='{.data.tls\.crt}' | base64 -d >"$ca"
ip=$(dig +short "$NOM" @"$DNS_LABO" | head -1)
requete() { curl -s --max-time 5 --cacert "$ca" --resolve "$NOM:80:$ip" --resolve "$NOM:443:$ip" "$@"; }
# l'état d'une route vis-à-vis de sa passerelle : accepted, et la raison
etat_route() {
	k -n "$1" get httproute "$2" -o jsonpath='{range .status.parents[*].conditions[?(@.type=="Accepted")]}{.status} ({.reason}){end}'
}

efface
KUBECONFIG_LABO=$KUBECONFIG_LABO ../traefik.sh 2>&1 | grep -v x-kubernetes-list-type

titre "1. Les classes de passerelle"
k get gatewayclass -o custom-columns='CLASSE:.metadata.name,CONTROLEUR:.spec.controllerName' | sed 's/^/  /'

titre "2. La passerelle de l'équipe plateforme"
k apply -f passerelle.yaml >/dev/null
k -n passerelles wait --for=condition=Ready certificate/lab-internal --timeout=120s >/dev/null
k -n passerelles wait --for=condition=Programmed gateway/lab --timeout=120s >/dev/null
k -n passerelles get gateway lab -o custom-columns='PASSERELLE:.metadata.name,CLASSE:.spec.gatewayClassName,ADRESSE:.status.addresses[0].value,PROGRAMMEE:.status.conditions[?(@.type=="Programmed")].status' | sed 's/^/  /'
echo "  certificat : $(k -n passerelles get certificate lab-internal -o jsonpath='{.spec.dnsNames}, prêt : {.status.conditions[0].status}')"

titre "3. Les routes de l'équipe boutique"
# l'espace de noms d'abord, et son compte de service : un pod créé avant
# que le compte default existe est refusé
k create namespace boutique --save-config >/dev/null
until k -n boutique get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k apply -f ../../stockage/volume/boutique.yaml -f ../../stockage/volume/postgres-sans-volume.yaml >/dev/null
k label namespace boutique passerelle=lab >/dev/null
k -n boutique wait --for=condition=Available deployment --all --timeout=300s >/dev/null
k apply -f routes.yaml >/dev/null
until [ "$(etat_route boutique boutique)" = "True (Accepted)" ]; do sleep 1; done
echo "  route vers-https : $(etat_route boutique vers-https) ; route boutique : $(etat_route boutique boutique)"
# le certificat vaut à partir de sa signature, à l'heure du labo (III.3.2)
debut=$(k -n passerelles get secret lab-internal-tls -o jsonpath='{.data.tls\.crt}' | base64 -d |
	openssl x509 -noout -startdate | cut -d= -f2)
until [ "$(date +%s)" -gt "$(date -d "$debut" +%s)" ]; do sleep 1; done
sleep 2
echo "https://$NOM/ :"
echo "  $(requete "https://$NOM/")"
echo "http://$NOM/ -> $(requete -o /dev/null -w 'HTTP %{http_code} vers %{redirect_url}' "http://$NOM/")"

titre "4. Une route d'un espace de noms non autorisé"
k apply -f intrus.yaml >/dev/null
until [ -n "$(etat_route intrus detournement)" ]; do sleep 1; done
echo "  route intrus/detournement : $(etat_route intrus detournement)"

titre "5. Un canari"
k apply -f canari.yaml >/dev/null
k -n boutique wait --for=condition=Available deployment/boutique-canari --timeout=300s >/dev/null
sleep 3
echo "200 requêtes sur https://$NOM/, réparties par pod :"
for _ in $(seq 200); do requete "https://$NOM/"; echo; done | grep pod |
	sed -E 's/.*"pod":"(boutique(-canari)?)-.*/\1/' | sort | uniq -c |
	awk '{printf "  %-16s %3d requêtes (%d %%)\n", $2, $1, $1 / 2}'
