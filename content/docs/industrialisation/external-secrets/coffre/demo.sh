#!/usr/bin/env bash
# Chapitre V.5.1 : le secret hors de git.
#   make labo-complet && ./demo.sh
#
# 1. Où est le mot de passe de PostgreSQL aujourd'hui ?
# 2. Il passe dans Vault : un mot de passe tiré au hasard, jamais affiché.
# 3. ESO le recopie en Secret Kubernetes (../secretstore.yaml,
#    ../externalsecret.yaml).
# 4. La boutique et PostgreSQL, sans Secret écrit dans leurs manifestes.
#
# Labo complet par défaut (KUBECONFIG_LABO), ESO installé (../eso.sh, que le
# script lance). Crée dans Vault un rôle, une politique et un secret, et
# l'espace de noms boutique ; tout est supprimé à la fin. Durée : 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../vault.sh
. ../vault.sh
trap 'nettoie_tout; rm -rf "$tmp"' EXIT
montre() {
	local n=$1; shift
	echo "\$ $*" | sed "s|$RACINE|.|g" | fold -s -w 74 | sed -e '$!s/ *$/ \\/' -e '2,$s/^/    /'
	{ bash -c "$*" 2>&1 || true; } | fold -s -w 80 | head -"$n" | sed 's/ *$//' || true
}

../eso.sh
nettoie_tout

titre "1. Où est le mot de passe aujourd'hui ?"
montre 3 git -C "$RACINE" grep -l moulin-a-cafe-1923 -- content \| wc -l
echo "  (des fichiers suivis par git, sur GitHub, lisibles par tous)"

titre "2. Le mot de passe, dans Vault"
prepare_vault
echo "  politique boutique-lecture et rôle boutique créés dans Vault"
mdp=$(openssl rand -base64 24)
echo "  secret/boutique/postgres, version $(ecrit_mdp "$mdp")"
unset mdp
vault GET secret/metadata/boutique/postgres | python3 -c '
import json, sys
d = json.load(sys.stdin)["data"]
print("  versions : %s, la plus récente créée le %s" % (len(d["versions"]),
      d["versions"][str(d["current_version"])]["created_time"][:19]))'

titre "3. ESO le recopie en Secret Kubernetes"
espace_boutique
debut=$(date +%s)
kubectl apply -f ../secretstore.yaml -f ../externalsecret.yaml >/dev/null
until kubectl -n boutique get secret postgres >/dev/null 2>&1; do sleep 1; done
echo "  Secret postgres créé $(($(date +%s) - debut)) s après l'ExternalSecret"
montre 3 kubectl -n boutique get secretstore
montre 3 kubectl -n boutique get externalsecret
montre 6 kubectl -n boutique get secret postgres -o \
	jsonpath="'{.metadata.ownerReferences[0].kind}/{.metadata.ownerReferences[0].name} ; clés : {.data}'" \
	\| sed -E "'s/\"password\":\"[^\"]*\"/\"password\":(masqué)/'"
echo

titre "4. La boutique et PostgreSQL, sans Secret dans leurs manifestes"
boutique_sans_secret
kubectl -n boutique rollout status deployment --timeout=300s >/dev/null
kubectl -n boutique wait --for=condition=Ready pod/client --timeout=300s >/dev/null
echo "  /readyz : $(kubectl -n boutique exec client -- curl -s http://boutique/readyz)"
echo "  /produits : $(kubectl -n boutique exec client -- curl -s -o /dev/null -w '%{http_code}' http://boutique/produits)"
montre 3 grep -c moulin-a-cafe-1923 ../secretstore.yaml ../externalsecret.yaml
