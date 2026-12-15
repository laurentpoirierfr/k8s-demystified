# Fonctions communes aux démonstrations du chapitre V.5 (à charger par « . »).
# Elles parlent à Vault par son API, avec le jeton racine du labo, lu dans
# l'environnement, jamais écrit ni affiché.

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
RACINE=$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)
VAULT=https://192.168.56.20:8200
tmp=$(mktemp -d)
# l'autorité du certificat de Vault, celle que Vault Secrets Operator utilise
kubectl -n vault-secrets-operator-system get secret vault-ca -o jsonpath='{.data.ca\.crt}' |
	base64 -d >"$tmp/vault-ca.crt"
VAULT_JETON=$("$RACINE/labo/labo-complet.sh" mdp vault)

titre() { printf '\n== %s\n' "$1"; }
vault() {   # vault MÉTHODE CHEMIN [JSON]
	curl -s --cacert "$tmp/vault-ca.crt" -H "X-Vault-Token: $VAULT_JETON" -X "$1" \
		"$VAULT/v1/$2" ${3:+-d "$3"}
}
# écrit un mot de passe dans Vault, sans qu'il passe par la ligne de commande
ecrit_mdp() {   # ecrit_mdp MOT_DE_PASSE : nouvelle version de secret/boutique/postgres
	python3 -c 'import json, sys; print(json.dumps({"data": {"password": sys.argv[1]}}))' "$1" |
		curl -s --cacert "$tmp/vault-ca.crt" -H "X-Vault-Token: $VAULT_JETON" -X POST \
			-d @- "$VAULT/v1/secret/data/boutique/postgres" |
		python3 -c 'import json, sys; print(json.load(sys.stdin)["data"]["version"])'
}
# la politique et le rôle de la boutique : lire secret/boutique/*, depuis le
# compte boutique-secrets de l'espace de noms boutique, et lui seul
prepare_vault() {
	vault PUT sys/policies/acl/boutique-lecture \
		'{"policy": "path \"secret/data/boutique/*\" { capabilities = [\"read\"] }"}' >/dev/null
	vault POST auth/kubernetes/role/boutique '{"bound_service_account_names": ["boutique-secrets"],
		"bound_service_account_namespaces": ["boutique"], "token_policies": ["boutique-lecture"],
		"token_ttl": "10m"}' >/dev/null
}
# un espace de noms boutique, avec l'autorité de Vault que lira ESO
espace_boutique() {
	kubectl create namespace boutique --save-config >/dev/null
	until kubectl -n boutique get serviceaccount default >/dev/null 2>&1; do sleep 1; done
	kubectl -n boutique create secret generic vault-ca --from-file=ca.crt="$tmp/vault-ca.crt" >/dev/null
}
# la boutique du chapitre III.5 et son PostgreSQL, sans le Secret écrit en clair
boutique_sans_secret() {
	cat "$RACINE/content/docs/application/ressources/boutique.yaml" - \
		"$RACINE/content/docs/application/stockage/volume/postgres-pvc.yaml" <<<"---" |
		python3 -c '
import re, sys
docs = re.split(r"^---$", sys.stdin.read(), flags=re.M)
garde = [d for d in docs if d.strip() and not re.search(r"^kind: (Secret|Namespace)$", d, re.M)]
print("\n---\n".join(d.strip("\n") for d in garde))' | kubectl apply -f - >/dev/null
}
nettoie_tout() {
	set +e
	for ns in boutique catalogue; do
		kubectl delete namespace "$ns" --ignore-not-found --wait=false >/dev/null 2>&1
	done
	until ! kubectl get namespace boutique >/dev/null 2>&1 && ! kubectl get namespace catalogue >/dev/null 2>&1; do sleep 1; done
	vault DELETE auth/kubernetes/role/boutique >/dev/null
	vault DELETE sys/policies/acl/boutique-lecture >/dev/null
	vault DELETE secret/metadata/boutique/postgres >/dev/null
	return 0
}
