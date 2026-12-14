#!/usr/bin/env bash
# Chapitre V.1.3 : version et appVersion d'un chart.
#   make labo-complet && ./demo.sh
#
# Le chart de la boutique (../helm/boutique : version 0.1.0, appVersion
# 0.4.0), et ce que chacun croit qui tourne :
# 1. installé tel quel ;
# 2. avec un tag d'image forcé dans les valeurs ;
# 3. paqueté avec une version et une appVersion choisies (helm package) ;
# 4. la charte de Traefik, installée au chapitre III.3.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée l'espace de noms
# boutique-versions, supprimé à la fin. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
NS=boutique-versions
CHART=../helm/boutique
titre() { printf '\n== %s\n' "$1"; }
efface() {
	helm uninstall boutique -n "$NS" >/dev/null 2>&1 || true
	kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! kubectl get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
tmp=$(mktemp -d)
trap 'efface; rm -rf "$tmp"' EXIT
montre() {
	local n=$1; shift
	echo "\$ $*" | sed "s|$tmp|\$tmp|g" | fold -s -w 74 | sed -e '$!s/ *$/ \\/' -e '2,$s/^/    /'
	{ bash -c "$*" 2>&1 || true; } | sed "s|$tmp|\$tmp|g" | fold -s -w 80 | head -"$n" | sed 's/ *$//' || true
}
# ce que chacun dit de la version : helm list, l'étiquette, l'image, la boutique
verite() {
	kubectl -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
	until [ "$(kubectl -n "$NS" get pods -l app.kubernetes.io/name=boutique --no-headers | wc -l)" = 1 ]; do sleep 1; done
	kubectl -n "$NS" wait --for=condition=Ready pod -l app.kubernetes.io/name=boutique --timeout=120s >/dev/null
	helm list -n "$NS" -o json | python3 -c '
import json, sys
r = json.load(sys.stdin)[0]
print("  helm list            : chart %s, APP VERSION %s" % (r["chart"], r["app_version"]))'
	echo "  étiquette du pod     : app.kubernetes.io/version=$(kubectl -n "$NS" get pods -l app.kubernetes.io/name=boutique \
		-o jsonpath='{.items[0].metadata.labels.app\.kubernetes\.io/version}')"
	echo "  image en service     : $(kubectl -n "$NS" get deployment boutique -o jsonpath='{.spec.template.spec.containers[0].image}' | sed 's|.*/||')"
	echo "  la boutique répond   : $(kubectl -n "$NS" exec client -- curl -s --max-time 5 http://boutique/ |
		sed -E 's/.*"version":"([^"]+)".*/version \1/')"
}

efface
titre "1. Le chart, installé tel quel"
montre 8 helm show chart $CHART \| grep -E "'^(name|version|appVersion)'"
kubectl create namespace "$NS" >/dev/null
until kubectl -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
kubectl -n "$NS" run client --image=docker.io/curlimages/curl:8.17.0 -- sleep infinity >/dev/null
montre 2 helm install boutique $CHART -n boutique-versions --wait --timeout 5m \| head -1
verite

titre "2. Un tag forcé dans les valeurs"
montre 2 helm upgrade boutique $CHART -n boutique-versions --set image.tag=0.3.0 \
	--wait \| head -1
verite

titre "3. Une version et une appVersion choisies (helm package)"
montre 2 helm package $CHART --version 0.2.0 --app-version 0.3.0 -d "$tmp"
montre 4 helm show chart "$tmp/boutique-0.2.0.tgz" \| grep -E "'^(version|appVersion)'"
montre 2 helm upgrade boutique "$tmp/boutique-0.2.0.tgz" -n boutique-versions --wait \| head -1
verite

titre "4. La charte de Traefik, installée au chapitre III.3"
echo "\$ helm list -n traefik -o json   (colonnes choisies)"
helm list -n traefik -o json | python3 -c '
import json, sys
r = json.load(sys.stdin)[0]
print("  chart %s, APP VERSION %s" % (r["chart"], r["app_version"]))'
echo "  image en service : $(kubectl -n traefik get deployment traefik -o jsonpath='{.spec.template.spec.containers[0].image}')"
