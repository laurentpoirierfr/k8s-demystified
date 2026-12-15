#!/usr/bin/env bash
# Annexe G.3 : un secret tourné dans Vault, suivi par Reloader.
#   make labo-complet && ./demo.sh
#
# La boutique du chapitre V.5 : son mot de passe est lu dans Vault par ESO,
# qui le recopie dans le Secret postgres toutes les 15 s.
# 1. Une annotation : la boutique suit le Secret postgres.
# 2. Le mot de passe change dans Vault : ESO met le Secret à jour, Reloader
#    redémarre la boutique ; mais PostgreSQL a toujours l'ancien mot de
#    passe. Un client compte les réponses pendant ce temps.
# 3. Le mot de passe changé aussi dans PostgreSQL : la mise à jour se termine.
# Les mots de passe sont tirés au hasard, et jamais affichés.
#
# Labo complet (KUBECONFIG_LABO) ; ESO et Reloader installés ; crée dans
# Vault un rôle, une politique et un secret, et l'espace de noms boutique ;
# tout est supprimé à la fin. Durée : environ 6 minutes.
set -euo pipefail
cd "$(dirname "$0")"
source ../commun.sh
ES=$DOCS/industrialisation/external-secrets
# shellcheck source=../../../industrialisation/external-secrets/vault.sh
. "$ES/vault.sh"
trap 'nettoie_tout; rm -rf "$tmp"' EXIT

empreinte() {   # une empreinte du mot de passe du Secret : il a changé, ou non
	kubectl -n boutique get secret postgres -o jsonpath='{.data.password}' | sha256sum | cut -c1-12
}
# trafic SECONDES : un client interroge la boutique toutes les 0,1 s ;
# rend le nombre de réponses par code (000 : pas de réponse en 2 s)
trafic() {
	kubectl -n "$NS" exec client -- sh -c "fin=\$((\$(date +%s) + $1))
		while [ \$(date +%s) -lt \$fin ]; do
			curl -s -o /dev/null -m 2 -w '%{http_code}\n' boutique/produits
			sleep 0.1
		done" | sort | uniq -c | awk '{printf "  %s × %s\n", $1, $2}'
}

"$ES/eso.sh" >/dev/null
../reloader.sh >/dev/null
nettoie_tout
prepare_vault
ecrit_mdp "$(openssl rand -base64 24)" >/dev/null
espace_boutique
kubectl apply -f "$ES/secretstore.yaml" -f "$ES/externalsecret.yaml" >/dev/null
until kubectl -n boutique get secret postgres >/dev/null 2>&1; do sleep 1; done
boutique_sans_secret
kubectl -n boutique rollout status deployment --timeout=300s >/dev/null
kubectl -n boutique wait --for=condition=Ready pod/client --timeout=300s >/dev/null

titre "1. La boutique suit le Secret postgres"
montre kubectl -n boutique annotate deploy boutique secret.reloader.stakater.com/reload=postgres
echo "  révision $(revision boutique) ; empreinte du Secret : $(empreinte)"

titre "2. Le mot de passe change dans Vault"
avant=$(empreinte)
trafic 90 >"$tmp/trafic" &
sleep 5
debut=$(date +%s)
echo "  secret/boutique/postgres, version $(ecrit_mdp "$(openssl rand -base64 24)")"
until [ "$(empreinte)" != "$avant" ]; do sleep 1; done
echo "  Secret postgres mis à jour par ESO $(($(date +%s) - debut)) s plus tard"
until [ "$(revision boutique)" != 1 ]; do sleep 1; done
echo "  révision $(revision boutique) de la boutique $(($(date +%s) - debut)) s plus tard"
wait
echo "  90 s de requêtes pendant ce temps :"
cat "$tmp/trafic"
pods boutique
montre kubectl -n boutique get deploy boutique
nouveau=$(kubectl -n boutique get pods -l app=boutique --sort-by=.metadata.creationTimestamp \
	-o jsonpath='{.items[-1:].metadata.name}')
echo "  le journal de $nouveau :"
kubectl -n boutique logs "$nouveau" | grep -m1 'base' | python3 -c '
import json, sys
print(" ".join(json.loads(sys.stdin.read())["erreur"].split()))' |
	fold -s -w 72 | sed 's/^/    /; s/ *$//'

titre "3. Le mot de passe changé aussi dans PostgreSQL"
trafic 60 >"$tmp/trafic" &
sleep 2
debut=$(date +%s)
# le nouveau mot de passe, lu dans le Secret, passé à psql par l'entrée standard
kubectl -n boutique get secret postgres -o jsonpath='{.data.password}' | base64 -d |
	python3 -c 'import sys; m = sys.stdin.read().replace("'\''", "'\'''\''"); print("ALTER USER postgres PASSWORD '\''%s'\'';" % m)' |
	kubectl -n boutique exec -i deploy/postgres -- psql -q -U postgres
echo "  ALTER USER postgres PASSWORD …, par psql"
kubectl -n boutique rollout status deploy/boutique --timeout=300s >/dev/null
echo "  mise à jour terminée $(($(date +%s) - debut)) s plus tard"
wait
echo "  60 s de requêtes pendant ce temps :"
cat "$tmp/trafic"
until [ "$(kubectl -n boutique get pods -l app=boutique --no-headers | wc -l)" = 2 ]; do sleep 1; done
pods boutique
