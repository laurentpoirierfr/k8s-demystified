#!/usr/bin/env bash
# Chapitre II.2.1 : une commande ou un fichier.
#   make labo && ./demo.sh
#
# 1. Une commande impérative ne se rejoue pas : « create » deux fois échoue.
# 2. Un fichier se rejoue : « apply » deux fois ne change rien la seconde fois.
# 3. Quel que soit l'état de départ, « apply » ramène au fichier.
#
# Utilise l'espace de noms boutique (créé par le manifeste), supprimé à la fin.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
MANIFESTE=../manifeste/boutique.yaml
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
# supprime un espace de noms et attend qu'il ait vraiment disparu
efface() {
	k delete namespace "$@" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	for ns in "$@"; do until ! k get namespace "$ns" >/dev/null 2>&1; do sleep 1; done; done
}
nettoie() { efface boutique demo-imperatif; }
trap nettoie EXIT
nettoie

titre "1. Impératif : la même commande, deux fois"
k create namespace demo-imperatif >/dev/null
for essai in 1 2; do
	echo "\$ kubectl create deployment boutique --image=…/boutique:0.1.0   (essai $essai)"
	k -n demo-imperatif create deployment boutique --image=ghcr.io/laurentpoirierfr/boutique:0.1.0 2>&1 |
		sed -E 's/^error: failed to create deployment: /  refusé : /; s/^Error from server \(AlreadyExists\): /  refusé : /; s/^deployment/  deployment/' || true
done

titre "2. Déclaratif : le même fichier, deux fois"
for essai in 1 2; do
	echo "\$ kubectl apply -f boutique.yaml   (essai $essai)"
	k apply -f "$MANIFESTE" | sed 's/^/  /'
done

titre "3. Quel que soit l'état de départ"
k -n boutique rollout status deployment/boutique --timeout=180s >/dev/null
k -n boutique delete service postgres >/dev/null
k -n boutique scale deployment boutique --replicas=4 >/dev/null
echo "à la main : Service postgres supprimé, boutique passée à 4 copies"
echo "\$ kubectl apply -f boutique.yaml"
k apply -f "$MANIFESTE" | sed 's/^/  /'
echo "copies de la boutique demandées : $(k -n boutique get deployment boutique -o jsonpath='{.spec.replicas}')"
echo "Service postgres : $(k -n boutique get service postgres -o name)"
