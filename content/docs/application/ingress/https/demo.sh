#!/usr/bin/env bash
# Chapitre III.3.2 : HTTPS, et le certificat qui va avec.
#   make labo-complet && ./demo.sh
#
# 1. L'Ingress demande un certificat : cert-manager le fait signer par
#    l'autorité du labo, et le range dans un Secret.
# 2. HTTPS vu du poste : avec l'autorité du labo, sans elle, et sans le nom.
# 3. HTTP redirigé vers HTTPS, par un middleware de Traefik.
#
# Les requêtes partent du poste ; le DNS du labo donne l'adresse. L'autorité
# du labo est lue dans le cluster (Secret lab-ca-secret). Installe Traefik
# s'il manque (../traefik.sh) et la boutique dans l'espace de noms boutique,
# supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
DNS_LABO=192.168.56.20
NS=boutique
NOM=boutique.lab.internal
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; efface' EXIT
ca=$tmp/ca-du-labo.crt
k -n cert-manager get secret lab-ca-secret -o jsonpath='{.data.tls\.crt}' | base64 -d >"$ca"
# un client ordinaire : les seules autorités publiques, sans celle du labo
publiques=$tmp/autorites-publiques.crt
cat /usr/share/ca-certificates/mozilla/*.crt >"$publiques"
mkdir "$tmp/vide"                 # et pas le dossier d'autorités du système
ip=$(dig +short "$NOM" @"$DNS_LABO" | head -1)
resout=(--resolve "$NOM:80:$ip" --resolve "$NOM:443:$ip")

efface
KUBECONFIG_LABO=$KUBECONFIG_LABO ../traefik.sh 2>&1 | grep -v x-kubernetes-list-type
# l'espace de noms d'abord, et son compte de service : un pod créé avant
# que le compte default existe est refusé
k create namespace boutique --save-config >/dev/null
until k -n boutique get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k apply -f ../../stockage/volume/boutique.yaml -f ../../stockage/volume/postgres-sans-volume.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment --all --timeout=300s >/dev/null

titre "1. Le certificat"
debut=$(date +%s)
k apply -f https.yaml >/dev/null
until k -n "$NS" get certificate boutique-tls >/dev/null 2>&1; do sleep 0.5; done
k -n "$NS" wait --for=condition=Ready certificate/boutique-tls --timeout=120s >/dev/null
echo "Certificate boutique-tls créé par cert-manager, prêt en $(($(date +%s) - debut)) s"
k -n "$NS" get certificate boutique-tls -o jsonpath='  noms : {.spec.dnsNames}{"\n"}  autorité : {.spec.issuerRef.kind}/{.spec.issuerRef.name}{"\n"}  valable jusqu au : {.status.notAfter}{"\n"}  renouvelé à partir du : {.status.renewalTime}{"\n"}'
echo "Secret boutique-tls : $(k -n "$NS" get secret boutique-tls -o jsonpath='{.type}'), clés $(k -n "$NS" get secret boutique-tls -o jsonpath='{.data}' | grep -o '"[a-z.]*":' | tr -d '":' | tr '\n' ' ' | sed 's/ $//')"

# le certificat vaut à partir de sa signature, à l'heure du labo : on attend
# que l'horloge du poste, en retard de quelques secondes, ait passé ce moment
debut=$(k -n "$NS" get secret boutique-tls -o jsonpath='{.data.tls\.crt}' | base64 -d |
	openssl x509 -noout -startdate | cut -d= -f2)
until [ "$(date +%s)" -gt "$(date -d "$debut" +%s)" ]; do sleep 1; done

titre "2. HTTPS vu du poste"
echo "curl https://$NOM/ avec l'autorité du labo :"
echo "  $(curl -s --max-time 5 --cacert "$ca" "${resout[@]}" "https://$NOM/")"
echo "  certificat présenté : $(echo | openssl s_client -connect "$ip:443" -servername "$NOM" 2>/dev/null |
	openssl x509 -noout -ext subjectAltName -issuer | grep -v Alternative | tr -s ' \n' ' ' | sed 's/^ //; s/ $//')"
echo "le même, avec les seules autorités publiques :"
curl -s --max-time 5 --cacert "$publiques" --capath "$tmp/vide" "${resout[@]}" "https://$NOM/" >/dev/null 2>&1 ||
	echo "  curl échoue (code $?) : $(curl -sS --max-time 5 --cacert "$publiques" --capath "$tmp/vide" "${resout[@]}" "https://$NOM/" 2>&1 |
		head -1 | sed 's/^curl: ([0-9]*) .*verify result: //; s/ ([0-9]*)$//')"
echo "la même adresse, sans dire le nom (pas de SNI) :"
echo "  certificat présenté : $(echo | openssl s_client -connect "$ip:443" -noservername 2>/dev/null |
	openssl x509 -noout -subject | sed 's/ *$//')"

titre "3. HTTP redirigé vers HTTPS"
echo "avant : http://$NOM/ -> $(curl -s -o /dev/null --max-time 5 -w '%{http_code}' "${resout[@]}" "http://$NOM/")"
k apply -f redirection.yaml >/dev/null
sleep 3
echo "après : http://$NOM/ -> $(curl -s -o /dev/null --max-time 5 -w '%{http_code} vers %{redirect_url}' "${resout[@]}" "http://$NOM/")"
echo "        https://$NOM/ -> $(curl -s -o /dev/null --max-time 5 -w '%{http_code}' --cacert "$ca" "${resout[@]}" "https://$NOM/")"
