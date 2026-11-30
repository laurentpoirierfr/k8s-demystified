#!/usr/bin/env bash
# Chapitre II.2.2 : ce que contient un manifeste, et ce que Kubernetes y ajoute.
#   make labo && ./demo.sh
#
# 1. Le serveur d'API documente chaque champ (kubectl explain).
# 2. spec (ce qu'on veut) et status (ce qui est), generation et observedGeneration.
# 3. Les étiquettes relient le Deployment à ses pods.
# 4. Un champ mal orthographié est refusé.
#
# Utilise l'espace de noms boutique, supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; k delete namespace boutique --wait=false >/dev/null 2>&1 || true' EXIT
# supprime un espace de noms et attend qu'il ait vraiment disparu
efface() {
	k delete namespace "$@" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	for ns in "$@"; do until ! k get namespace "$ns" >/dev/null 2>&1; do sleep 1; done; done
}
efface boutique
etat() {
	k -n boutique get deployment boutique -o jsonpath='  spec.replicas={.spec.replicas}  generation={.metadata.generation}  observedGeneration={.status.observedGeneration}  readyReplicas={.status.readyReplicas}{"\n"}' |
		sed 's/readyReplicas=$/readyReplicas=(absent)/'
}

titre "1. Ce que dit le serveur d'API d'un champ"
echo "\$ kubectl explain deployment.spec.replicas"
k explain deployment.spec.replicas | grep -vE '^\s*$' | sed -n '1,6p' | cut -c1-78 | sed 's/^/  /'

titre "2. spec et status"
k apply -f boutique.yaml >/dev/null
echo "juste après apply :"
etat
k -n boutique rollout status deployment/boutique --timeout=180s >/dev/null
echo "une fois les copies prêtes :"
etat
sed 's/^  replicas: 2$/  replicas: 3/' boutique.yaml >"$tmp/boutique.yaml"
k apply -f "$tmp/boutique.yaml" >/dev/null
echo "après apply d'un fichier à 3 copies :"
etat
k -n boutique rollout status deployment/boutique --timeout=180s >/dev/null
echo "une fois les 3 copies prêtes :"
etat
echo
echo "les conditions écrites par le contrôleur :"
k -n boutique get deployment boutique \
	-o jsonpath='{range .status.conditions[*]}  {.type}={.status}  ({.reason}){"\n"}{end}'

titre "3. Les étiquettes relient le Deployment à ses pods"
echo "sélecteur du Deployment : app=$(k -n boutique get deployment boutique -o jsonpath='{.spec.selector.matchLabels.app}')"
k -n boutique get pods -l app=boutique -o custom-columns='POD:.metadata.name,ÉTIQUETTES:.metadata.labels' |
	sed -E 's/map\[//; s/\]$//'

titre "4. Un champ mal orthographié"
sed 's/^  replicas: 2$/  replica: 2/' boutique.yaml >"$tmp/faute.yaml"
echo "\$ kubectl apply -f faute.yaml   (replica au lieu de replicas)"
k apply -f "$tmp/faute.yaml" 2>&1 | grep -oE 'unknown field "[^"]*"' | sort -u | sed 's/^/  refusé : /' || true
