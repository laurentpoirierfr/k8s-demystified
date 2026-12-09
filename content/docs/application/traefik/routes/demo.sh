#!/usr/bin/env bash
# Chapitre III.7.1 : routes et middlewares de Traefik.
#   make labo-complet && ./demo.sh
#
# La boutique derrière une IngressRoute, avec trois middlewares :
# 1. des en-têtes de sécurité, sur toutes les routes ;
# 2. un mot de passe sur /metrics ;
# 3. un frein sur /calcul, la route coûteuse : 20 requêtes d'un coup.
# 4. Ce que Traefik en a compris : son API, par kubectl port-forward.
#
# Les requêtes partent du poste ; le DNS du labo donne l'adresse. Installe
# Traefik s'il manque (../../ingress/traefik.sh) et la boutique dans
# l'espace de noms boutique, supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
DNS_LABO=192.168.56.20
NS=boutique
NOM=boutique.lab.internal
PORT_API=18080
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
pf=""
termine() {
	set +e
	[ -n "$pf" ] && kill "$pf" 2>/dev/null
	k delete -f tableau-de-bord.yaml --ignore-not-found >/dev/null 2>&1
	efface
}
trap termine EXIT
ip=$(dig +short "$NOM" @"$DNS_LABO" | head -1)
c() { curl -s --max-time 10 --resolve "$NOM:80:$ip" "$@"; }

efface
KUBECONFIG_LABO=$KUBECONFIG_LABO ../../ingress/traefik.sh 2>&1 | grep -v x-kubernetes-list-type
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k apply -f ../../ressources/boutique.yaml -f ../../stockage/volume/postgres-sans-volume.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment --all --timeout=300s >/dev/null
k apply -f middlewares.yaml -f route.yaml >/dev/null
until [ "$(c -o /dev/null -w '%{http_code}' "http://$NOM/")" = 200 ]; do sleep 1; done

titre "1. Les en-têtes de sécurité, sur toutes les routes"
echo "curl -I http://$NOM/ :"
c -I "http://$NOM/" | grep -iE '^(HTTP|x-)' | tr -d '\r' | sed 's/^/  /'

titre "2. Un mot de passe sur /metrics"
echo "sans mot de passe : $(c -o /dev/null -w '%{http_code}' "http://$NOM/metrics")"
echo "mauvais mot de passe : $(c -o /dev/null -w '%{http_code}' -u exploitation:moulin "http://$NOM/metrics")"
echo "avec le bon :"
c -u exploitation:grain-de-cafe-42 "http://$NOM/metrics" | grep '^boutique_' | head -2 | sed 's/^/  /'
echo "et la page d'accueil, toujours ouverte : $(c -o /dev/null -w '%{http_code}' "http://$NOM/")"

titre "3. Un frein sur /calcul : 2 par seconde, 5 d'avance"
for vague in 1 2; do
	codes=$(for _ in $(seq 20); do c -o /dev/null -w '%{http_code}\n' "http://$NOM/calcul?n=1000" & done; wait)
	echo "vague $vague, 20 requêtes d'un coup : $(sort <<<"$codes" | uniq -c | awk '{printf "%s × %s, ", $1, $2}' | sed 's/, $//')"
	[ "$vague" = 1 ] && { echo "  (3 s de pause)"; sleep 3; }
done
echo "la page d'accueil, pendant ce temps : $(c -o /dev/null -w '%{http_code}' "http://$NOM/")"
echo "un refus vu du client :"
for _ in $(seq 10); do c -o /dev/null "http://$NOM/calcul?n=1000"; done
c -i "http://$NOM/calcul?n=1000" | tr -d '\r' | grep -iE '^(HTTP|retry-after|x-ratelimit)' | sed 's/^/  /'

titre "4. Ce que Traefik a compris : son API"
k apply -f tableau-de-bord.yaml >/dev/null
sleep 2
kubectl --kubeconfig "$KUBECONFIG_LABO" -n traefik port-forward deploy/traefik "$PORT_API:8080" >/dev/null 2>&1 &
pf=$!
until curl -s -o /dev/null "localhost:$PORT_API/api/version"; do sleep 0.5; done
sleep 2
echo "les routeurs de l'espace de noms boutique, dans l'ordre où Traefik les essaie :"
curl -s "localhost:$PORT_API/api/http/routers" | python3 -c '
import json, sys
routeurs = [r for r in json.load(sys.stdin) if r["name"].startswith("boutique-")]
for r in sorted(routeurs, key=lambda r: -r.get("priority", 0)):
    print("  " + r["rule"].replace("Host(`boutique.lab.internal`)", "Host(…)"))
    print("    priorité", r.get("priority"), "; middlewares :",
          ", ".join(m.split("@")[0].removeprefix("boutique-") for m in r.get("middlewares", [])))'
