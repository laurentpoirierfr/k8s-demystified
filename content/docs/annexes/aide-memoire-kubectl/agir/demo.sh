#!/usr/bin/env bash
# Annexe B.2 : agir sur le cluster, les commandes de l'aide-mémoire.
#   make labo-complet && ./demo.sh
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap 'efface; rm -f boutique-3.yaml' EXIT
boutique
sed 's/replicas: 2/replicas: 3/' "$DOCS/application/ressources/boutique.yaml" >boutique-3.yaml

titre "1. Voir avant d'appliquer"
montre 12 kubectl diff -f boutique-3.yaml \| grep "'^[-+] '"
montre 8 kubectl apply -f boutique-3.yaml
montre 2 kubectl rollout status deploy/boutique -n boutique \| tail -1

titre "2. Changer une valeur, sans fichier"
montre 2 kubectl scale deploy/boutique -n boutique --replicas=2
montre 2 kubectl set env deploy/boutique -n boutique NIVEAU_JOURNAL=debug
montre 2 kubectl label deploy/boutique -n boutique equipe=vitrine
montre 2 kubectl annotate deploy/boutique -n boutique \
	kubernetes.io/change-cause="'journal détaillé'"
montre 2 kubectl patch deploy/boutique -n boutique -p "'{\"spec\":{\"revisionHistoryLimit\":5}}'"

titre "3. Déployer, revenir en arrière"
kubectl -n "$NS" rollout status deploy/boutique --timeout=120s >/dev/null
montre 6 kubectl rollout history deploy/boutique -n boutique
montre 8 kubectl rollout undo deploy/boutique -n boutique
montre 2 kubectl rollout status deploy/boutique -n boutique \| tail -1
montre 2 kubectl rollout restart deploy/boutique -n boutique
montre 2 kubectl rollout status deploy/boutique -n boutique \| tail -1

titre "4. Supprimer"
avant=$(kubectl -n "$NS" get pods -l app=boutique -o name | sort)
p=$(head -1 <<<"$avant"); p=${p#pod/}
montre 2 kubectl delete pod "$p" -n boutique
kubectl -n "$NS" wait --for=condition=Available deploy/boutique --timeout=120s >/dev/null
until [ "$(kubectl -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 2 ]; do sleep 1; done
montre 4 kubectl get pods -n boutique -l app=boutique \
	-o custom-columns=NOM:.metadata.name,ÉTAT:.status.phase
echo "  le pod supprimé est remplacé par le ReplicaSet, sous un autre nom"
