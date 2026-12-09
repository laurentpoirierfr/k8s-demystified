#!/usr/bin/env bash
# Chapitre III.7.3 : le TLS mutuel (mTLS).
#   make labo-complet && ./demo.sh
#
# La vitrine en HTTPS, et Traefik exige du client un certificat signé par
# l'autorité du labo (TLSOption clientAuth). Puis, du poste :
# 1. les certificats, émis par cert-manager ;
# 2. un client sans certificat ;
# 3. un client avec un certificat d'une autre autorité ;
# 4. la caisse du magasin de Lyon, avec le sien : ce que reçoit la vitrine.
#
# Les requêtes partent du poste ; le DNS du labo donne l'adresse. Installe
# Traefik s'il manque (../../ingress/traefik.sh) et la vitrine dans l'espace
# de noms boutique, supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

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
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; efface' EXIT
ip=$(dig +short "$NOM" @"$DNS_LABO" | head -1)
c() { curl -s --max-time 10 --resolve "$NOM:443:$ip" --cacert "$tmp/ca.crt" "$@"; }
# l'erreur de curl, sans le préfixe : « curl: (56) … »
erreur() {
	c -S -o /dev/null "$@" "https://$NOM/" 2>&1 | head -1 |
		sed -E 's/^curl: \(([0-9]+)\).*routines::(.*), errno.*/curl échoue (code \1) : \2/'
}
sujet() {
	openssl x509 -noout -subject -ext subjectAltName -issuer -enddate -in "$1" 2>/dev/null |
		grep -vE 'Alternative|^subject=$' | sed 's/^ *//; s/^/    /'
}
pret() {   # attend que l'horloge du poste ait passé le début de validité
	local debut
	debut=$(openssl x509 -noout -startdate -in "$1" | cut -d= -f2)
	until [ "$(date +%s)" -gt "$(date -d "$debut" +%s)" ]; do sleep 1; done
}

efface
KUBECONFIG_LABO=$KUBECONFIG_LABO ../../ingress/traefik.sh 2>&1 | grep -v x-kubernetes-list-type
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
# l'autorité du labo : son certificat public seulement, jamais sa clé
k -n cert-manager get secret lab-ca-secret -o jsonpath='{.data.tls\.crt}' | base64 -d >"$tmp/ca.crt"
k -n "$NS" create secret generic autorite-clients --from-file=ca.crt="$tmp/ca.crt" >/dev/null
k apply -f ../../ingress/controleur/vitrine.yaml -f certificats.yaml -f mtls.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment/vitrine --timeout=300s >/dev/null
k -n "$NS" wait --for=condition=Ready certificate/vitrine-tls certificate/caisse-lyon --timeout=120s >/dev/null
# la caisse reçoit son certificat et sa clé (ici, copiés sur le poste)
k -n "$NS" get secret caisse-lyon -o jsonpath='{.data.tls\.crt}' | base64 -d >"$tmp/caisse.crt"
k -n "$NS" get secret caisse-lyon -o jsonpath='{.data.tls\.key}' | base64 -d >"$tmp/caisse.key"
k -n "$NS" get secret vitrine-tls -o jsonpath='{.data.tls\.crt}' | base64 -d >"$tmp/vitrine.crt"
pret "$tmp/vitrine.crt"; pret "$tmp/caisse.crt"
sleep 3

titre "1. Les certificats, émis par cert-manager"
echo "  le serveur, vitrine-tls :"; sujet "$tmp/vitrine.crt"
echo "  le client, caisse-lyon :"; sujet "$tmp/caisse.crt"
echo "    usage : $(openssl x509 -noout -ext extendedKeyUsage -in "$tmp/caisse.crt" | tail -1 | sed 's/^ *//')"

titre "2. Un client sans certificat"
echo "  $(erreur)"

titre "3. Un client avec le certificat d'une autre autorité"
# antidaté d'une heure : seule son autorité doit pouvoir le faire refuser
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
	-not_before "$(date -u -d '-1 hour' +%Y%m%d%H%M%SZ)" -days 1 \
	-subj "/CN=caisse-lyon/O=Boutique" -keyout "$tmp/faux.key" -out "$tmp/faux.crt" 2>/dev/null
echo "  même nom (CN=caisse-lyon), mais signé par lui-même :"
echo "  $(erreur --cert "$tmp/faux.crt" --key "$tmp/faux.key")"

titre "4. La caisse de Lyon, avec son certificat"
echo "  code : $(c -o /dev/null -w '%{http_code}' --cert "$tmp/caisse.crt" --key "$tmp/caisse.key" "https://$NOM/")"
echo "  la vitrine reçoit, de Traefik :"
c --cert "$tmp/caisse.crt" --key "$tmp/caisse.key" "https://$NOM/" | tr -d '\r' |
	grep '^X-Forwarded-Tls-Client-Cert-Info:' | cut -d' ' -f2 | python3 -c '
import re, sys, time, urllib.parse
# un certificat par élément de la chaîne : Subject="…";NA="échéance"
infos = urllib.parse.unquote(sys.stdin.read().strip())
for sujet, na in re.findall(r"Subject=\"([^\"]*)\";NA=\"([0-9]+)\"", infos):
    print("    Subject=%s ; échéance %s" % (sujet, time.strftime("%Y-%m-%d", time.gmtime(int(na)))))'
