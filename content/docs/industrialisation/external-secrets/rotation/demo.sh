#!/usr/bin/env bash
# Chapitre V.5.2 : la rotation d'un secret.
#   make labo-complet && ./demo.sh
#
# La boutique tourne avec son mot de passe lu dans Vault par ESO (comme en
# V.5.1). Puis le mot de passe change dans Vault :
# 1. en combien de temps le Secret Kubernetes suit-il ?
# 2. que devient la boutique, avant puis après un redémarrage ?
# 3. le mot de passe changé aussi dans PostgreSQL.
# Les mots de passe sont tirés au hasard, et jamais affichés.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée dans Vault un rôle, une
# politique et un secret, et l'espace de noms boutique ; tout est supprimé à
# la fin. Durée : environ 4 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../vault.sh
. ../vault.sh
trap 'nettoie_tout; rm -rf "$tmp"' EXIT
empreinte() {   # une empreinte du mot de passe du Secret : il a changé, ou non
	kubectl -n boutique get secret postgres -o jsonpath='{.data.password}' | sha256sum | cut -c1-12
}
pret() { kubectl -n boutique exec client -- curl -s --max-time 3 http://boutique/readyz; }

../eso.sh >/dev/null
nettoie_tout
prepare_vault
ecrit_mdp "$(openssl rand -base64 24)" >/dev/null
espace_boutique
kubectl apply -f ../secretstore.yaml -f ../externalsecret.yaml >/dev/null
until kubectl -n boutique get secret postgres >/dev/null 2>&1; do sleep 1; done
boutique_sans_secret
kubectl -n boutique rollout status deployment --timeout=300s >/dev/null
kubectl -n boutique wait --for=condition=Ready pod/client --timeout=300s >/dev/null
echo "la boutique : $(pret) ; empreinte du Secret : $(empreinte)"

titre "1. Le mot de passe change dans Vault"
avant=$(empreinte)
echo "  secret/boutique/postgres, version $(ecrit_mdp "$(openssl rand -base64 24)")"
debut=$(date +%s)
until [ "$(empreinte)" != "$avant" ]; do sleep 1; done
echo "  Secret postgres mis à jour $(($(date +%s) - debut)) s plus tard ; empreinte : $(empreinte)"

titre "2. Et la boutique ?"
echo "  sans redémarrer : $(pret)"
kubectl -n boutique rollout restart deployment/boutique >/dev/null
sleep 30
echo "  après rollout restart (30 s) :"
kubectl -n boutique get pods -l app=boutique --no-headers | awk '{print "    " $1, $2, $3}'
p=$(kubectl -n boutique get pods -l app=boutique --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1:].metadata.name}')
echo "  le journal de $p :"
kubectl -n boutique logs "$p" | grep -m1 'base' | python3 -c '
import json, sys
print(" ".join(json.loads(sys.stdin.read())["erreur"].split()))' |
	fold -s -w 72 | sed 's/^/    /; s/ *$//'
kubectl -n boutique rollout undo deployment/boutique >/dev/null 2>&1 || true

titre "3. Le mot de passe changé aussi dans PostgreSQL"
# le nouveau mot de passe, lu dans le Secret, passé à psql par l'entrée standard
kubectl -n boutique get secret postgres -o jsonpath='{.data.password}' | base64 -d |
	python3 -c 'import sys; m = sys.stdin.read().replace("'\''", "'\'''\''"); print("ALTER USER postgres PASSWORD '\''%s'\'';" % m)' |
	kubectl -n boutique exec -i deploy/postgres -- psql -q -U postgres
echo "  ALTER USER postgres PASSWORD …, par psql"
kubectl -n boutique rollout restart deployment/boutique >/dev/null
kubectl -n boutique rollout status deployment/boutique --timeout=300s >/dev/null
until [ "$(kubectl -n boutique get pods -l app=boutique --no-headers | wc -l)" = 2 ]; do sleep 1; done
echo "  après un nouveau rollout restart : $(pret)"
kubectl -n boutique get pods -l app=boutique --no-headers | awk '{print "    " $1, $2, $3}'
