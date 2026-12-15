#!/usr/bin/env bash
# Chapitre V.8.3 : propriétaires, droits, chef et finaliseur.
#   make labo-complet && ./demo.sh
#
# 1. Les propriétaires : chaque objet créé porte une ownerReference vers
#    la Boutique.
# 2. Les droits : ce que le compte de l'opérateur peut faire, et ce qu'il
#    ne peut pas (lire les Secrets).
# 3. Deux copies, un chef : le bail (Lease) ; le chef supprimé, l'autre
#    copie le reprend.
# 4. Le finaliseur : l'opérateur arrêté, une Boutique supprimée reste en
#    suppression ; l'opérateur revenu, elle part, et ses objets avec elle.
#
# Labo complet (KUBECONFIG_LABO), image publiée de l'opérateur ; tout est
# supprimé à la fin, CRD comprise. Durée : environ 3 minutes.
set -euo pipefail
cd "$(dirname "$0")"
source ../commun.sh

base
operateur
kubectl apply -f "$OP/config/exemples/boutique.yaml" >/dev/null
prete

titre "1. Les propriétaires"
montre kubectl -n boutique get deployment boutique \
	-o jsonpath="'{.metadata.ownerReferences}'" \| python3 -m json.tool

titre "2. Les droits"
sa=system:serviceaccount:boutique-operateur:boutique-operateur
for droit in "update boutiques" "update boutiques/status" "create deployments" \
	"delete deployments" "get secrets" "create pods"; do
	printf '  %-26s %s\n' "$droit" "$(kubectl auth can-i $droit -n boutique --as=$sa || true)"
done

titre "3. Deux copies, un chef"
montre kubectl -n boutique-operateur get pods
chef1=$(chef)
echo "  le chef : $chef1"
echo "  le bail (Lease) boutique-operateur.demystified.laurentpoirierfr.github.io"
kubectl -n boutique-operateur get lease boutique-operateur.demystified.laurentpoirierfr.github.io \
	-o jsonpath='  détenu par {.spec.holderIdentity}{"\n"}  pour {.spec.leaseDurationSeconds} s, renouvelé à {.spec.renewTime}{"\n"}' |
	sed 's/_[0-9a-f-]*$//' 
t0=$SECONDS
montre kubectl -n boutique-operateur delete pod "$chef1" --wait=false \| fold -s -w 76 \| sed "'s/ *\$//'"
until c=$(chef) && [ -n "$c" ] && [ "$c" != "$chef1" ]; do sleep 0.5; done
echo "  nouveau chef en $((SECONDS - t0)) s : $c"
kubectl -n boutique-operateur rollout status deploy/boutique-operateur --timeout=300s >/dev/null
kubectl -n boutique scale deployment/boutique --replicas=4 >/dev/null
until [ "$(kubectl -n boutique get deploy boutique -o jsonpath='{.spec.replicas}')" = 2 ]; do sleep 0.2; done
echo "  dérive (4 copies) défaite par le nouveau chef :"
kubectl -n boutique-operateur logs "$c" --since=30s | python3 -c '
import json, sys
for l in sys.stdin:
    try:
        d = json.loads(l)
    except ValueError:
        continue
    if "genre" in d:
        print("  %s %s : %s" % (d["genre"], d["nom"], d["operation"]))'

titre "4. Le finaliseur"
montre kubectl -n boutique get boutique boutique -o jsonpath="'{.metadata.finalizers}'"
echo
montre kubectl -n boutique-operateur scale deployment/boutique-operateur --replicas=0
kubectl -n boutique-operateur wait --for=delete pod -l app=boutique-operateur --timeout=120s >/dev/null
montre kubectl -n boutique delete boutique boutique --wait=false \| fold -s -w 76 \| sed "'s/ *\$//'"
sleep 10
echo "  10 s plus tard :"
kubectl -n boutique get boutique boutique \
	-o jsonpath='  suppression demandée à {.metadata.deletionTimestamp}{"\n"}  finaliseurs : {.metadata.finalizers}{"\n"}'
objets
t0=$SECONDS
montre kubectl -n boutique-operateur scale deployment/boutique-operateur --replicas=1
until ! kubectl -n boutique get boutique boutique >/dev/null 2>&1; do sleep 0.2; done
echo "  Boutique partie $((SECONDS - t0)) s après le retour de l'opérateur"
until ! kubectl -n boutique get deploy boutique >/dev/null 2>&1; do sleep 0.2; done
echo "  et ses objets, $((SECONDS - t0)) s après (ramasse-miettes) :"
objets
