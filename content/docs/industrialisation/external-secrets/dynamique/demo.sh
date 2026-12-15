#!/usr/bin/env bash
# Chapitre V.5.4 : des identifiants à durée de vie, créés par Vault.
#   make labo-complet && ./demo.sh
#
# 1. Le moteur database de Vault : chaque lecture crée un utilisateur
#    PostgreSQL, qui expire au bout de 2 minutes.
# 2. Le mot de passe de l'administrateur, changé par Vault : lui seul le
#    connaît désormais.
# 3. ESO demande des identifiants chaque minute (VaultDynamicSecret) ;
#    Reloader redémarre la boutique ; un client compte les réponses.
# 4. Tout révoquer : les utilisateurs disparaissent, leurs connexions sont
#    coupées ; combien de temps la boutique reste-t-elle sans base ?
# Aucun mot de passe n'est affiché.
#
# Labo complet (KUBECONFIG_LABO), ESO et Reloader installés par ../eso.sh
# et l'annexe G ; crée dans Vault un moteur, un rôle et une politique, et
# l'espace de noms boutique ; tout est supprimé à la fin. Durée : environ
# 8 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../vault.sh
. ../vault.sh
DOCS=$RACINE/content/docs
NOEUD=192.168.56.11   # un nœud du labo : le NodePort 30432 y mène à PostgreSQL

montre() {
	echo "\$ $*" | fold -s -w 74 | sed '2,$s/^/    /; s/ *$//; $!s/$/ \\/'
	eval "$@"
}
# pret : la boutique à jour, et plus aucun ancien pod
pret() {
	kubectl -n boutique rollout status deployment/boutique --timeout=300s >/dev/null
	until [ "$(kubectl -n boutique get pods -l app=boutique --no-headers | wc -l)" = 2 ]; do sleep 1; done
}
psql_pg() { kubectl -n boutique exec deploy/postgres -- psql -U postgres -Atq -c "$1"; }
# utilisateurs : les utilisateurs créés par Vault, et leur date d'expiration
utilisateurs() {
	psql_pg "SELECT rolname || '  expire ' || to_char(rolvaliduntil AT TIME ZONE 'UTC', 'HH24:MI:SS')
		FROM pg_roles WHERE rolname LIKE 'v-%' ORDER BY rolvaliduntil" | sed 's/^/  /'
}
nb_utilisateurs() { psql_pg "SELECT count(*) FROM pg_roles WHERE rolname LIKE 'v-%'"; }
# connexions : qui est connecté à la base, depuis la boutique
connexions() {
	psql_pg "SELECT usename, count(*) FROM pg_stat_activity
		WHERE usename LIKE 'v-%' OR (usename = 'postgres' AND client_addr IS NOT NULL)
		GROUP BY 1 ORDER BY 1" | sed 's/|/ : /; s/^/  /; s/$/ connexion(s)/'
}
# court : v-root-boutique-HzBaaAkUr3gLuR0eituz-1797358055 → v-root-boutique-HzBa…-1797358055
court() { sed -E 's/(v-[a-z]+-boutique-[A-Za-z0-9]{4})[A-Za-z0-9]+-/\1…-/g'; }
nettoie() {
	set +e
	vault PUT sys/leases/revoke-prefix/boutique-db/creds/boutique >/dev/null
	vault DELETE sys/mounts/boutique-db >/dev/null
	vault DELETE sys/policies/acl/boutique-db >/dev/null
	nettoie_tout
	rm -rf "$tmp"
}
trap nettoie EXIT

../eso.sh >/dev/null
nettoie_tout
set -e   # nettoie_tout le retire
# la boutique du III.5, avec un mot de passe d'administrateur tiré au hasard
# la politique et le rôle Vault de la boutique : lire boutique-db/creds/boutique
vault PUT sys/policies/acl/boutique-db \
	'{"policy": "path \"boutique-db/creds/boutique\" { capabilities = [\"read\"] }"}' >/dev/null
vault POST auth/kubernetes/role/boutique '{"bound_service_account_names": ["boutique-secrets"],
	"bound_service_account_namespaces": ["boutique"], "token_policies": ["boutique-db"],
	"token_ttl": "10m"}' >/dev/null
espace_boutique
kubectl -n boutique create secret generic postgres \
	--from-literal=password="$(openssl rand -base64 24)" >/dev/null
boutique_sans_secret
kubectl apply -f postgres-nodeport.yaml >/dev/null
kubectl -n boutique wait --for=condition=Available deployment/postgres deployment/boutique --timeout=300s >/dev/null
kubectl -n boutique wait --for=condition=Ready pod/client --timeout=300s >/dev/null
# les droits de la boutique, portés par un rôle sans connexion ; les
# utilisateurs de Vault en seront membres
psql_pg "CREATE ROLE boutique_app NOLOGIN;
	GRANT USAGE, CREATE ON SCHEMA public TO boutique_app;
	GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO boutique_app;
	GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO boutique_app;" >/dev/null

titre "1. Le moteur database de Vault"
vault POST sys/mounts/boutique-db '{"type": "database"}' >/dev/null
# la connexion de Vault à la base : le mot de passe de l'administrateur
# passe par l'entrée standard, jamais par la ligne de commande
kubectl -n boutique get secret postgres -o jsonpath='{.data.password}' | base64 -d |
	python3 -c 'import json, sys; print(json.dumps({
    "plugin_name": "postgresql-database-plugin",
    "connection_url": "postgresql://{{username}}:{{password}}@" + sys.argv[1] + ":30432/postgres?sslmode=disable",
    "username": "postgres", "password": sys.stdin.read(),
    "allowed_roles": ["boutique"]}))' "$NOEUD" |
	curl -s --cacert "$tmp/vault-ca.crt" -H "X-Vault-Token: $VAULT_JETON" -X POST -d @- \
		"$VAULT/v1/boutique-db/config/postgres" >/dev/null
vault POST boutique-db/roles/boutique "$(python3 -c 'import json; print(json.dumps({
    "db_name": "postgres", "default_ttl": "2m", "max_ttl": "10m",
    "creation_statements": [
        "CREATE ROLE \"{{name}}\" LOGIN PASSWORD '"'"'{{password}}'"'"' VALID UNTIL '"'"'{{expiration}}'"'"' IN ROLE boutique_app"],
    "revocation_statements": [
        "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE usename = '"'"'{{name}}'"'"'",
        "DROP ROLE IF EXISTS \"{{name}}\""]}))')" >/dev/null
echo "  rôle boutique : CREATE ROLE … VALID UNTIL … IN ROLE boutique_app"
echo "  durée de vie 2 min (10 min au plus, renouvellements compris)"
echo "  révocation : pg_terminate_backend, puis DROP ROLE"
for i in 1 2; do
	vault GET boutique-db/creds/boutique | python3 -c 'import json, sys
r = json.load(sys.stdin)
print("  lecture %s : utilisateur %s, bail de %d s" % (sys.argv[1], r["data"]["username"], r["lease_duration"]))' "$i" | court
done
echo "  dans PostgreSQL :"
utilisateurs | court

titre "2. Seul Vault connaît le mot de passe de l'administrateur"
vault POST boutique-db/rotate-root/postgres >/dev/null
echo "  rotate-root : Vault a changé le mot de passe de postgres"
echo "  le mot de passe du Secret postgres, essayé par le réseau :"
kubectl -n boutique exec deploy/postgres -- sh -c \
	'PGPASSWORD=$POSTGRES_PASSWORD psql -h postgres -U postgres -Atc "SELECT 1" 2>&1' 2>/dev/null |
	sed 's/^psql: error: //' | fold -s -w 74 | sed 's/^/  /; s/ *$//' || true

titre "3. Des identifiants neufs chaque minute"
kubectl -n boutique create serviceaccount boutique-secrets >/dev/null
montre kubectl apply -f generateur.yaml
kubectl -n boutique wait --for=condition=Ready externalsecret/postgres --timeout=120s >/dev/null
echo "  Secret postgres-dynamique : utilisateur $(kubectl -n boutique get secret postgres-dynamique \
	-o jsonpath='{.data.username}' | base64 -d | court)"
montre kubectl -n boutique patch deployment boutique --patch-file boutique-dynamique.yaml
pret
echo "  la boutique est connectée en :"
connexions | court
# un client interroge la boutique toutes les 0,2 s pendant 4 minutes
kubectl -n boutique exec client -- sh -c 'fin=$(($(date +%s) + 240))
	while [ $(date +%s) -lt $fin ]; do
		curl -s -o /dev/null -m 2 -w "%{http_code}\n" boutique/produits; sleep 0.2
	done' >"$tmp/trafic" &
client=$!
echo "  pendant 4 minutes (toutes les 40 s) :"
printf '  %-6s %-34s %-12s %s\n' "temps" "utilisateur du Secret" "révision" "utilisateurs v-"
t0=$SECONDS
for i in 0 1 2 3 4 5 6; do
	[ "$i" = 0 ] || sleep 40
	printf '  %-6s %-34s %-12s %s\n' "$((SECONDS - t0)) s" \
		"$(kubectl -n boutique get secret postgres-dynamique -o jsonpath='{.data.username}' | base64 -d | court)" \
		"$(kubectl -n boutique get deploy boutique -o jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}')" \
		"$(nb_utilisateurs)"
done
wait "$client" || true
echo "  réponses du client :"
sort "$tmp/trafic" | uniq -c | awk '{printf "    %s × %s\n", $1, $2}'
echo "  PostgreSQL, maintenant :"
utilisateurs | court

titre "4. Tout révoquer"
pret
kubectl -n boutique exec client -- sh -c 'fin=$(($(date +%s) + 100))
	while [ $(date +%s) -lt $fin ]; do
		echo "$(date +%s) $(curl -s -o /dev/null -m 2 -w "%{http_code}" boutique/produits)"; sleep 0.2
	done' >"$tmp/trafic" &
client=$!
sleep 10
revoque=$(date +%s)
montre vault PUT sys/leases/revoke-prefix/boutique-db/creds/boutique
echo "  utilisateurs v- dans PostgreSQL : $(nb_utilisateurs)"
echo "  connexions de la boutique :"
connexions | court | grep . || echo "  (aucune)"
wait "$client" || true
python3 - "$tmp/trafic" "$revoque" <<'PY'
import sys
revoque = int(sys.argv[2])
lignes = [l.split() for l in open(sys.argv[1]) if len(l.split()) == 2]
apres = [(int(t) - revoque, c) for t, c in lignes if int(t) >= revoque]
erreurs = [t for t, c in apres if c != "200"]
print("  réponses après la révocation : %d, dont %d en erreur" % (len(apres), len(erreurs)))
if erreurs:
    print("  erreurs de la seconde %d à la seconde %d" % (min(erreurs), max(erreurs)))
codes = {}
for t, c in apres:
    codes[c] = codes.get(c, 0) + 1
for c in sorted(codes):
    print("    %d × %s" % (codes[c], c))
PY
pret
echo "  la boutique, reconnectée en :"
connexions | court
