# Annexe G : ce que partagent les démonstrations (source).
# Labo complet (KUBECONFIG_LABO) ; Reloader installé par ../reloader.sh ;
# la boutique dans l'espace de noms boutique, supprimé à la fin.
KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
NS=boutique
DOCS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
CONFIG=$DOCS/application/configuration/configmap

titre() { printf '\n== %s\n' "$1"; }
# montre CMD… : la commande (repliée à 74 colonnes), puis sa sortie
montre() {
	echo "\$ $*" | fold -s -w 74 | sed '2,$s/^/    /; s/ *$//; $!s/$/ \\/'
	eval "$@"
}
efface() {
	kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! kubectl get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
# boutique_iii1 : la boutique du chapitre III.1, sa configuration et sa vitrine
boutique_iii1() {
	efface
	kubectl apply -f "$CONFIG/boutique.yaml" -f "$CONFIG/config.yaml" >/dev/null
	kubectl -n "$NS" wait --for=condition=Available deployment/postgres deployment/boutique \
		deployment/vitrine --timeout=300s >/dev/null
}
# pods APP : les pods d'une application, nom et âge
pods() {
	kubectl -n "$NS" get pods -l app="$1" --no-headers |
		awk '$3 != "Terminating" {print "  " $1, $2, $3, $5}'
}
# revision DEPLOYMENT : le numéro de révision du Deployment
revision() {
	kubectl -n "$NS" get deploy "$1" -o jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}'
}
# delai : la valeur de DELAI_ARRET vue par la vitrine
delai() { kubectl -n "$NS" exec deploy/vitrine -- printenv DELAI_ARRET; }
# change CLÉ VALEUR : modifie une clé du ConfigMap boutique-config
change() {
	kubectl -n "$NS" patch configmap boutique-config --type=merge \
		-p "{\"data\":{\"$1\":\"$2\"}}" >/dev/null
}
# journal_reloader [N] : les N dernières lignes du journal de Reloader, champs choisis
journal_reloader() {
	kubectl -n reloader logs deploy/reloader-reloader --since=10m | grep 'Changes detected' |
		tail -"${1:-4}" | python3 -c '
import json, sys
for l in sys.stdin:
    try:
        d = json.loads(l)
    except ValueError:
        continue
    print("  " + d.get("msg", ""))' | fold -s -w 74 | sed 's/^\([^ ]\)/    \1/; s/ *$//'
}
trap efface EXIT
