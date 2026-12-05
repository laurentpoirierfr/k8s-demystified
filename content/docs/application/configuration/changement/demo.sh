#!/usr/bin/env bash
# Chapitre III.1.3 : changer la configuration sans surprise.
#   make labo-complet && ./demo.sh
#
# 1. On modifie un ConfigMap ordinaire : aucun pod ne redémarre.
# 2. Le ConfigMap généré par Kustomize : un nom à empreinte, immuable.
# 3. On change son contenu : nouveau nom, et la mise à jour progressive part
#    d'elle-même.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin. Travaille sur une copie de
# kustomization.yaml et bandeau.txt. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
NS=boutique
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
pret() { k -n "$NS" wait --for=condition=Available deployment/postgres deployment/boutique deployment/vitrine --timeout=300s >/dev/null; }
rs() { k -n "$NS" get replicasets -l app=boutique --no-headers | wc -l; }
configmaps() {
	k -n "$NS" get configmaps --no-headers -o custom-columns='N:.metadata.name,I:.immutable' |
		grep boutique-config | awk '{printf "  %-28s immuable : %s\n", $1, ($2 == "true" ? "oui" : "non")}'
}
bandeau() { k -n "$NS" exec deploy/vitrine -- cat /config/bandeau.txt; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; efface' EXIT
efface

titre "1. Un ConfigMap ordinaire"
k apply -f ../configmap/boutique.yaml -f ../configmap/config.yaml >/dev/null
pret
echo "ReplicaSets de la boutique : $(rs)"
k -n "$NS" patch configmap boutique-config --type=merge -p '{"data":{"DELAI_ARRET":"15s"}}' >/dev/null
sleep 20
echo "DELAI_ARRET passé à 15s ; 20 s plus tard, ReplicaSets : $(rs)"
echo "variable vue par la vitrine : $(k -n "$NS" exec deploy/vitrine -- sh -c 'echo $DELAI_ARRET')"
efface

titre "2. Le ConfigMap généré par Kustomize"
# une copie de travail : la base (../configmap) et cette page
mkdir -p "$tmp/configmap" "$tmp/changement"
cp ../configmap/boutique.yaml ../configmap/kustomization.yaml "$tmp/configmap/"
cp kustomization.yaml bandeau.txt "$tmp/changement/"
k apply -k "$tmp/changement" >/dev/null
pret
configmaps
echo "le Deployment de la boutique y fait référence :"
echo "  $(k -n "$NS" get deployment boutique -o jsonpath='{.spec.template.spec.containers[0].envFrom[0].configMapRef.name}')"
echo "essai de modification :"
cm=$(k -n "$NS" get configmaps -o name | grep boutique-config)
k -n "$NS" patch "$cm" --type=merge -p '{"data":{"DELAI_ARRET":"15s"}}' 2>&1 >/dev/null |
	sed -E 's/^(The ConfigMap ".*" is invalid): /\1 :\n  /' | fold -s -w 76 | sed 's/^/  /' || true

titre "3. On change le bandeau"
echo "ReplicaSets de la boutique : $(rs) ; bandeau : $(bandeau)"
printf 'Livraison offerte dès 30 €\n' >"$tmp/changement/bandeau.txt"
debut=$(date +%s)
k apply -k "$tmp/changement" >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=120s >/dev/null
k -n "$NS" rollout status deployment/vitrine --timeout=120s >/dev/null
echo "mise à jour progressive terminée en $(($(date +%s) - debut)) s ; ReplicaSets : $(rs)"
until [ "$(k -n "$NS" get pods -l app=vitrine --no-headers | wc -l)" = 1 ]; do sleep 1; done
echo "bandeau vu par la vitrine : $(bandeau)"
echo "les ConfigMaps :"
configmaps
