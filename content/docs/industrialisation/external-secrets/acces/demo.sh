#!/usr/bin/env bash
# Chapitre V.5.3 : qui peut lire quoi, et ESO ou Vault Secrets Operator.
#   make labo-complet && ./demo.sh
#
# 1. L'espace de noms catalogue demande le secret de la boutique
#    (intrus.yaml) : que répond Vault ?
# 2. Le même secret, lu par ESO (../externalsecret.yaml) et par Vault Secrets
#    Operator (vso.yaml) : deux Secrets, la même valeur ?
# 3. Le mot de passe change dans Vault : qui suit, et en combien de temps ?
# Les mots de passe sont tirés au hasard, et jamais affichés.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée dans Vault un rôle, une
# politique et un secret, et les espaces de noms boutique et catalogue ; tout
# est supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../vault.sh
. ../vault.sh
trap 'nettoie_tout; rm -rf "$tmp"' EXIT
empreinte() {   # l'empreinte d'un Secret : sa valeur, sans la montrer
	kubectl -n boutique get secret "$1" -o jsonpath='{.data.password}' 2>/dev/null | sha256sum | cut -c1-12
}

../eso.sh >/dev/null
nettoie_tout
prepare_vault
ecrit_mdp "$(openssl rand -base64 24)" >/dev/null
espace_boutique

titre "1. L'espace de noms catalogue demande le secret de la boutique"
kubectl create namespace catalogue >/dev/null
until kubectl -n catalogue get serviceaccount default >/dev/null 2>&1; do sleep 1; done
kubectl -n catalogue create secret generic vault-ca --from-file=ca.crt="$tmp/vault-ca.crt" >/dev/null
kubectl apply -f intrus.yaml >/dev/null
sleep 10
kubectl -n catalogue get secretstore vault -o jsonpath='  SecretStore catalogue/vault : {.status.conditions[0].reason}{"\n"}  {.status.conditions[0].message}{"\n"}' |
	fold -s -w 76 | sed '3,$s/^/  /; s/ *$//'
echo "  et Vault, directement : $(kubectl -n catalogue create token boutique-secrets --duration=10m |
	python3 -c 'import json, sys; print(json.dumps({"role": "boutique", "jwt": sys.stdin.read().strip()}))' |
	curl -s --cacert "$tmp/vault-ca.crt" -X POST -d @- "$VAULT/v1/auth/kubernetes/login" |
	python3 -c 'import json, sys; print(json.load(sys.stdin).get("errors"))')"

titre "2. Le même secret, par ESO et par Vault Secrets Operator"
kubectl apply -f ../secretstore.yaml -f ../externalsecret.yaml -f vso.yaml >/dev/null
until kubectl -n boutique get secret postgres >/dev/null 2>&1 &&
	kubectl -n boutique get secret postgres-vso >/dev/null 2>&1; do sleep 1; done
for s in postgres postgres-vso; do
	printf '  Secret %-13s créé par %-18s empreinte %s\n' "$s" \
		"$(kubectl -n boutique get secret "$s" -o jsonpath='{.metadata.ownerReferences[0].kind}')" "$(empreinte "$s")"
done

titre "3. Le mot de passe change dans Vault"
avant=$(empreinte postgres)
echo "  secret/boutique/postgres, version $(ecrit_mdp "$(openssl rand -base64 24)")"
debut=$(date +%s); eso=""; vso=""
until [ -n "$eso" ] && [ -n "$vso" ]; do
	[ -z "$eso" ] && [ "$(empreinte postgres)" != "$avant" ] && eso=$(($(date +%s) - debut))
	[ -z "$vso" ] && [ "$(empreinte postgres-vso)" != "$avant" ] && vso=$(($(date +%s) - debut))
	sleep 1
done
echo "  ESO : $eso s ; Vault Secrets Operator : $vso s (relecture toutes les 15 s)"
echo "  empreintes : postgres $(empreinte postgres), postgres-vso $(empreinte postgres-vso)"
