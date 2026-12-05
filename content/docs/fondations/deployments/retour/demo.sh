#!/usr/bin/env bash
# Chapitre II.4.3 : l'historique, une mise à jour ratée, le retour arrière.
#   make labo && ./demo.sh
#
# 1. Deux mises à jour, chacune avec sa raison (change-cause) dans l'historique.
# 2. Une image qui n'existe pas : la mise à jour se bloque, le service continue.
# 3. rollout undo : retour à la version précédente.
#
# Utilise le manifeste du chapitre (../mise-a-jour/boutique.yaml) et
# l'espace de noms boutique, supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NS=boutique
IMG=ghcr.io/laurentpoirierfr/boutique
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
# met à jour l'image et note la raison dans l'historique
maj() {
	k -n "$NS" set image deployment/boutique boutique="$IMG:$1" >/dev/null
	k -n "$NS" annotate deployment/boutique kubernetes.io/change-cause="$2" --overwrite >/dev/null
}
historique() { k -n "$NS" rollout history deployment/boutique | sed -n '3,$p' | grep . | sed 's/^/  /'; }
# 20 appels au Service, depuis un pod de passage
# (un pod qu'on lit une fois terminé : avec run -i, les premières lignes se perdent)
sonde() {
	k -n "$NS" delete pod sonde --ignore-not-found --wait=true >/dev/null
	k -n "$NS" run sonde --restart=Never --image=docker.io/curlimages/curl:8.17.0 --command -- \
		sh -c 'for i in $(seq 1 20); do curl -s --max-time 2 -w " %{http_code}\n" -o /dev/null http://boutique:8080/; done' >/dev/null
	k -n "$NS" wait --for=jsonpath='{.status.phase}'=Succeeded pod/sonde --timeout=120s >/dev/null
	echo "  20 appels : $(k -n "$NS" logs sonde | grep -c ' 200$') réponses 200 ; copies prêtes : $(k -n "$NS" get deployment boutique -o jsonpath='{.status.readyReplicas}')"
}
trap efface EXIT
efface
k apply -f ../mise-a-jour/boutique.yaml >/dev/null
k -n "$NS" annotate deployment/boutique kubernetes.io/change-cause="installation 0.1.0" --overwrite >/dev/null
k -n "$NS" wait --for=condition=Available deployment/postgres deployment/boutique --timeout=300s >/dev/null

titre "1. L'historique"
maj 0.2.0 "passage en 0.2.0"
k -n "$NS" rollout status deployment/boutique --timeout=120s >/dev/null
historique

titre "2. Une image qui n'existe pas"
maj 9.9.9 "passage en 9.9.9 (erreur de frappe)"
sleep 75 # au-delà de progressDeadlineSeconds (60 s)
k -n "$NS" get deployment boutique -o jsonpath='{range .status.conditions[?(@.type=="Progressing")]}  Progressing={.status} ({.reason}){"\n"}{end}'
k -n "$NS" get pods -l app=boutique -o custom-columns='POD:.metadata.name,IMAGE:.spec.containers[0].image,ÉTAT:.status.containerStatuses[0].state' --no-headers |
	sed -E 's#ghcr.io/laurentpoirierfr/##; s/map\[running.*/en marche/; s/map\[waiting:map\[.*reason:([A-Za-z]+).*/en attente (\1)/' |
	awk '{printf "  %-30s %-16s %s %s %s\n", $1, $2, $3, $4, $5}'
echo "le service, pendant ce temps :"
sonde

titre "3. Retour arrière"
k -n "$NS" rollout undo deployment/boutique 2>&1 >/dev/null | fold -s -w 78
k -n "$NS" rollout status deployment/boutique --timeout=120s >/dev/null
echo "après rollout undo :"
k -n "$NS" get deployment boutique -o jsonpath='  image : {.spec.template.spec.containers[0].image}{"\n"}' | sed 's#ghcr.io/laurentpoirierfr/##'
historique
sonde
