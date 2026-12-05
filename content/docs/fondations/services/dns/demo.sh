#!/usr/bin/env bash
# Chapitre II.5.2 : le DNS du cluster.
#   make labo && ./demo.sh
#
# 1. Ce que le pod reçoit pour résoudre les noms (/etc/resolv.conf).
# 2. Les noms d'un Service, depuis son espace de noms et depuis un autre.
# 3. Un Service sans tête : le DNS donne les adresses des pods.
# 4. Ce que coûte un nom externe : les requêtes reçues par CoreDNS.
#
# Installe ../adresse/boutique.yaml et sans-tete.yaml (espace de noms
# boutique), plus un pod dans l'espace de noms back-office ; supprimés à la
# fin. Durée : environ 1 minute.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NS=boutique
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" back-office --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1 && ! k get namespace back-office >/dev/null 2>&1; do sleep 1; done
}
# résout un nom depuis un pod (getent : la résolution de la libc, comme curl)
resout() { # espace nom
	r=$(k -n "$1" exec client -- getent hosts "$2" 2>/dev/null | awk '{print $1}' | head -1 || true)
	printf '  %-12s %-38s -> %s\n' "$1" "$2" "${r:-introuvable}"
}
tmp=$(mktemp)
trap 'rm -f "$tmp"; efface' EXIT
efface
k apply -f ../adresse/boutique.yaml -f sans-tete.yaml >/dev/null
k create namespace back-office >/dev/null
k -n back-office run client --image=docker.io/curlimages/curl:8.17.0 --command -- sleep infinity >/dev/null
k -n "$NS" wait --for=condition=Available deployment/postgres deployment/boutique --timeout=300s >/dev/null
k -n "$NS" wait --for=condition=Ready pod/client --timeout=120s >/dev/null
k -n back-office wait --for=condition=Ready pod/client --timeout=120s >/dev/null
sleep 3

titre "1. Le resolv.conf d'un pod"
k -n "$NS" exec client -- cat /etc/resolv.conf | fold -s -w 70 | sed "s/ *$//; s/^/  /"
echo "adresse du Service kube-dns : $(k -n kube-system get service kube-dns -o jsonpath='{.spec.clusterIP}')"

titre "2. Les noms d'un Service"
echo "adresse du Service boutique : $(k -n "$NS" get service boutique -o jsonpath='{.spec.clusterIP}')"
printf '  %-12s %-38s    %s\n' DEPUIS NOM ADRESSE
for nom in boutique boutique.boutique boutique.boutique.svc.cluster.local postgres; do
	resout "$NS" "$nom"
done
for nom in boutique boutique.boutique postgres.boutique; do
	resout back-office "$nom"
done
code=$(k -n back-office exec client -- curl -s -o /dev/null -w '%{http_code}' http://boutique.boutique:8080/ || true)
echo "depuis back-office, http://boutique.boutique:8080/ : $code"

titre "3. Un Service sans tête"
k -n "$NS" get service boutique-pods --no-headers -o custom-columns='SERVICE:.metadata.name,ADRESSE:.spec.clusterIP' | sed 's/^/  /'
echo "  le DNS répond :"
k -n "$NS" exec client -- nslookup -type=a boutique-pods.boutique.svc.cluster.local 2>/dev/null |
	awk '/^Name:/ {n++} /^Address:/ && n {print "    " $2}' | sort -t. -k1,1n -k2,2n -k3,3n -k4,4n
echo "  les pods :"
k -n "$NS" get pods -l app=boutique -o jsonpath='{range .items[*]}{.status.podIP}{"\n"}{end}' |
	sort -t. -k1,1n -k2,2n -k3,3n -k4,4n | sed 's/^/    /'

titre "4. Ce que coûte un nom externe"
# Le CoreDNS du labo journalise chaque requête (plugin log) : on relit
# celles du pod client pour le nom demandé.
ipclient=$(k -n "$NS" get pod client -o jsonpath='{.status.podIP}')
requetes() { # nom
	local depuis
	depuis=$(date -u +%Y-%m-%dT%H:%M:%SZ)
	sleep 1
	# curl résout comme une application (getaddrinfo) ; le port 9 ne répond
	# pas : seule la résolution compte
	k -n "$NS" exec client -- curl -s -o /dev/null --max-time 2 "http://$1:9/" >/dev/null 2>&1 || true
	sleep 2
	k -n kube-system logs -l k8s-app=kube-dns --since-time="$depuis" --tail=-1 |
		grep -F "$ipclient:" | grep -F "${1%.}" |
		sed -E 's/.*"([A-Z]+) IN ([^ ]+) .*" ([A-Z]+) .*/\1 \2 \3/' >"$tmp" || true
	echo "curl http://$1:9/ : $(wc -l <"$tmp") requêtes"
	awk '{printf "  %-5s %-52s %s\n", $1, $2, $3}' "$tmp"
}
requetes www.example.com
requetes www.example.com.
