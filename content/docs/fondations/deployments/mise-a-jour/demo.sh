#!/usr/bin/env bash
# Chapitre II.4.2 : une mise à jour progressive, sous trafic continu.
#   make labo && ./demo.sh
#
# Un pod client appelle la boutique en continu (environ 15 requêtes par
# seconde) pendant qu'elle passe de la version 0.1.0 à la 0.2.0. Trois essais :
#   A. sans précaution : pas de sonde de disponibilité, arrêt immédiat ;
#   B. la sonde /readyz seule, arrêt immédiat ;
#   C. la sonde, et 5 s d'arrêt propre (DELAI_ARRET).
# Pour chacun : requêtes, erreurs, versions servies, durée de la mise à jour.
#
# Utilise l'espace de noms boutique, supprimé à la fin. Durée : environ 4 minutes.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
NS=boutique
V1=ghcr.io/laurentpoirierfr/boutique:0.1.0
V2=ghcr.io/laurentpoirierfr/boutique:0.2.0
CURL=docker.io/curlimages/curl:8.17.0
DUREE=45 # secondes de trafic par essai
k() { kubectl --context "$CTX" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
trap efface EXIT

# essai NOM : client en continu, mise à jour vers V2 au bout de 5 s, bilan
essai() {
	local nom=$1
	k -n "$NS" delete pod client --ignore-not-found --wait=true >/dev/null
	k -n "$NS" run client --image="$CURL" --restart=Never --command -- sh -c "
		fin=\$((\$(date +%s) + $DUREE))
		while [ \$(date +%s) -lt \$fin ]; do
			r=\$(curl -sS --max-time 1 -w ' %{http_code}' http://boutique:8080/ 2>&1 | tr -d '\\n')
			echo \"\$(date +%s) \$r\"
			sleep 0.05
		done" >/dev/null
	k -n "$NS" wait --for=condition=Ready pod/client --timeout=60s >/dev/null
	sleep 5
	local debut t0
	t0=$(date +%s)
	debut=$(date +%s%N)
	k -n "$NS" set image deployment/boutique boutique="$V2" >/dev/null
	k -n "$NS" rollout status deployment/boutique --timeout=180s >/dev/null
	local duree=$((($(date +%s%N) - debut) / 1000000))
	local t1
	t1=$(date +%s)
	k -n "$NS" wait --for=jsonpath='{.status.phase}'=Succeeded pod/client --timeout=120s >/dev/null
	k -n "$NS" logs client >"$tmp/$nom.log"
	local total erreurs v1 v2
	total=$(grep -c . "$tmp/$nom.log" || true)
	erreurs=$(grep -vc ' 200$' "$tmp/$nom.log" || true)
	v1=$(grep -c '"version":"0.1.0"' "$tmp/$nom.log" || true)
	v2=$(grep -c '"version":"0.2.0"' "$tmp/$nom.log" || true)
	echo "mise à jour terminée en $((duree / 1000)) s"
	echo "requêtes : $total, erreurs : $erreurs, servies en 0.1.0 : $v1, en 0.2.0 : $v2"
	if [ "$erreurs" -gt 0 ]; then
		echo "erreurs, en secondes depuis le début de la mise à jour (fin à $((t1 - t0)) s) :"
		grep -v ' 200$' "$tmp/$nom.log" | awk -v t0="$t0" '{print $1 - t0}' | sort -n | uniq -c |
			awk '{printf "  %+d s : %d erreur(s)\n", $2, $1}'
		echo "types d'erreur :"
		grep -v ' 200$' "$tmp/$nom.log" | cut -d' ' -f2- | sed -E 's/^curl: \([0-9]+\) //; s/ after [0-9]+ ms.*//; s/ [0-9]{3}$//' |
			sed -E 's/[0-9]+(\.[0-9]+){3}/<ip>/g; s/port [0-9]+/port <p>/g' | sort | uniq -c | sed 's/^ */  /'
	fi
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; efface' EXIT
efface
# installation : on attend la disponibilité, sans dépendre de progressDeadlineSeconds
pret() { k -n "$NS" wait --for=condition=Available "deployment/$1" --timeout=300s >/dev/null; }
k apply -f boutique.yaml >/dev/null
pret postgres
pret boutique

# Chaque essai fixe DELAI_ARRET explicitement : un kubectl apply du manifeste
# ne retirerait pas une variable ajoutée à la main (chapitre II.2).
titre "A. Sans précaution : pas de sonde, arrêt immédiat"
k -n "$NS" patch deployment boutique --type=json -p '[
	{"op": "remove", "path": "/spec/template/spec/containers/0/readinessProbe"}]' >/dev/null
k -n "$NS" set env deployment/boutique DELAI_ARRET=0 >/dev/null
pret boutique
until [ "$(k -n "$NS" get pods -l app=boutique --no-headers | wc -l)" -eq 4 ]; do sleep 1; done
essai sans

titre "B. La sonde seule : sonde /readyz, arrêt immédiat"
k apply -f boutique.yaml >/dev/null # retour au manifeste : 0.1.0 et la sonde
k -n "$NS" set env deployment/boutique DELAI_ARRET=0 >/dev/null
pret boutique
until [ "$(k -n "$NS" get pods -l app=boutique --no-headers | wc -l)" -eq 4 ]; do sleep 1; done
sleep 5
essai sonde

titre "C. La sonde et l'arrêt propre : sonde /readyz, 5 s d'arrêt propre"
k apply -f boutique.yaml >/dev/null
k -n "$NS" set env deployment/boutique DELAI_ARRET=5s >/dev/null
pret boutique
until [ "$(k -n "$NS" get pods -l app=boutique --no-headers | wc -l)" -eq 4 ]; do sleep 1; done
sleep 5
essai propre

titre "Les ReplicaSets après les mises à jour"
k -n "$NS" get replicasets -l app=boutique \
	-o custom-columns='REPLICASET:.metadata.name,IMAGE:.spec.template.spec.containers[0].image,VOULUES:.spec.replicas,PRÊTES:.status.readyReplicas' |
	sed 's#ghcr.io/laurentpoirierfr/##' | column -t
