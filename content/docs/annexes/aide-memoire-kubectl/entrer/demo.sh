#!/usr/bin/env bash
# Annexe B.3 : entrer dans un pod, le joindre, le dépanner, et savoir où
# l'on est ; les commandes de l'aide-mémoire.
#   make labo-complet && ./demo.sh
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin. Ouvre un port-forward local
# (port 18080), fermé à la fin. Durée : environ 1 minute.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
tmp=$(mktemp -d)
trap 'kill "$pf" 2>/dev/null || true; efface; rm -rf "$tmp" resolv.conf' EXIT
pf=
boutique
p=$(kubectl -n "$NS" get pods -l app=boutique -o jsonpath='{.items[0].metadata.name}')

titre "1. Entrer dans un pod"
montre 3 kubectl exec -n boutique client -- curl -s boutique/produits/1
montre 3 kubectl exec -n boutique deploy/postgres -- psql -U postgres -tAc "'select version()'" \| cut -c1-60
echo "la boutique est distroless : pas de shell"
montre 2 kubectl exec -n boutique "$p" -- sh -c true

titre "2. Copier un fichier"
montre 4 kubectl cp boutique/client:/etc/resolv.conf resolv.conf \&\& cat resolv.conf

titre "3. Joindre un Service depuis le poste"
echo "\$ kubectl port-forward -n boutique svc/boutique 18080:80 &"
kubectl -n "$NS" port-forward svc/boutique 18080:80 >"$tmp/pf.log" 2>&1 &
pf=$!
until grep -q Forwarding "$tmp/pf.log"; do sleep 1; done
head -1 "$tmp/pf.log"
montre 2 curl -s -o /dev/null -w "'%{http_code}\n'" localhost:18080/readyz

titre "4. Dépanner : un conteneur éphémère, un pod jetable"
montre 3 kubectl debug -n boutique "$p" --image=docker.io/library/busybox:1.37 \
	--target=boutique --container=enquete --quiet -- ps
until [ "$(kubectl -n "$NS" get pod "$p" -o jsonpath='{.status.ephemeralContainerStatuses[0].state.terminated.reason}')" = Completed ]; do sleep 1; done
montre 4 kubectl logs -n boutique "$p" -c enquete
montre 4 kubectl run -n boutique jetable --rm -i --restart=Never --quiet \
	--image=docker.io/library/busybox:1.37 -- sh -c "'sleep 3; wget -qO- boutique/produits/2'"

titre "5. Où suis-je, et qu'ai-je le droit de faire ?"
montre 3 kubectl config get-contexts -o name
montre 2 kubectl config current-context
montre 2 kubectl auth can-i delete pods -n boutique
montre 2 kubectl auth can-i delete pods -n boutique --as=system:serviceaccount:boutique:default
