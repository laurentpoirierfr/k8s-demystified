# Chapitre V.8 : ce que partagent les trois démonstrations (source).
# Labo complet (KUBECONFIG_LABO) ; l'opérateur dans boutique-operateur, la
# boutique dans boutique ; tout est supprimé à la fin, CRD comprise.
KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
NS=boutique
DOCS=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
OP=$(cd "$DOCS/../../exemples/operateur" && pwd)
CRD=$OP/config/crd/demystified.laurentpoirierfr.github.io_boutiques.yaml

titre() { printf '\n== %s\n' "$1"; }
# montre CMD… : la commande (repliée à 74 colonnes), puis sa sortie
montre() {
	echo "\$ $*" | fold -s -w 74 | sed '2,$s/^/    /; s/ *$//; $!s/$/ \\/'
	eval "$@"
}
# efface : les Boutiques d'abord, tant que l'opérateur tourne pour retirer
# leur finaliseur ; puis l'opérateur, ses droits et la CRD
efface() (
	set +e
	if kubectl -n boutique-operateur get deploy boutique-operateur >/dev/null 2>&1; then
		kubectl -n boutique-operateur scale deploy/boutique-operateur --replicas=1 >/dev/null
	fi
	if kubectl get crd boutiques.demystified.laurentpoirierfr.github.io >/dev/null 2>&1; then
		kubectl delete boutiques --all -A --timeout=120s >/dev/null 2>&1
	fi
	kubectl delete namespace "$NS" boutique-operateur --ignore-not-found --wait=false >/dev/null 2>&1
	kubectl delete -f "$OP/config/rbac/role.yaml" -f "$CRD" --ignore-not-found >/dev/null 2>&1
	kubectl delete clusterrolebinding boutique-operateur --ignore-not-found >/dev/null 2>&1
	for ns in "$NS" boutique-operateur; do
		until ! kubectl get namespace "$ns" >/dev/null 2>&1; do sleep 1; done
	done
)
trap efface EXIT

# base : l'espace de noms boutique, PostgreSQL et son Secret, le pod client
# (ceux du chapitre III.5) ; la boutique elle-même viendra d'une Boutique
base() {
	efface
	kubectl create namespace "$NS" >/dev/null
	until kubectl -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
	kubectl apply -f "$DOCS/application/stockage/volume/postgres-pvc.yaml" >/dev/null
	python3 -c 'import sys, yaml
for d in yaml.safe_load_all(open(sys.argv[1])):
    if d and d["kind"] in ("Secret", "Pod"):
        print("---"); print(yaml.safe_dump(d))' "$DOCS/application/ressources/boutique.yaml" |
		kubectl apply -f - >/dev/null
	kubectl -n "$NS" wait --for=condition=Available deployment/postgres --timeout=300s >/dev/null
	kubectl -n "$NS" wait --for=condition=Ready pod/client --timeout=300s >/dev/null
}
# operateur : la CRD, les droits et l'opérateur (deux copies)
operateur() {
	kubectl apply -f "$CRD" -f "$OP/config/rbac/role.yaml" \
		-f "$OP/config/deploiement/operateur.yaml" >/dev/null
	kubectl -n boutique-operateur rollout status deploy/boutique-operateur --timeout=300s >/dev/null
}
# prete : attend que la Boutique soit Pret=True
prete() {
	kubectl -n "$NS" wait --for=condition=Pret boutique/boutique --timeout=300s >/dev/null
}
# objets : les objets de la boutique, nom et âge
objets() {
	local o age
	for o in configmap/boutique-reglages deployment.apps/boutique service/boutique; do
		if age=$(kubectl -n "$NS" get "$o" --no-headers 2>/dev/null | awk '{print $NF}'); [ -n "$age" ]; then
			echo "  $o $age"
		else
			echo "  $o : absent"
		fi
	done
}
# chef : la copie de l'opérateur qui tient le bail
chef() {
	kubectl -n boutique-operateur get lease boutique-operateur.demystified.laurentpoirierfr.github.io \
		-o jsonpath='{.spec.holderIdentity}' | cut -d_ -f1
}
# journal : les lignes « objet rapproché » de l'opérateur, champs choisis
journal() {
	kubectl -n boutique-operateur logs -l app=boutique-operateur --since=30m |
		python3 -c '
import json, sys
for l in sys.stdin:
    try:
        d = json.loads(l)
    except ValueError:
        continue
    if "genre" in d:
        print("  %s %s : %s" % (d["genre"], d["nom"], d["operation"]))
    elif d.get("msg") == "ménage avant suppression":
        print("  ménage avant suppression")'
}
