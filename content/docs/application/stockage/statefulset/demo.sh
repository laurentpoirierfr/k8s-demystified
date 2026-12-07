#!/usr/bin/env bash
# Chapitre III.2.3 : le StatefulSet et son Service sans tête.
#   make labo-complet && ./demo.sh
#
# 1. PostgreSQL en StatefulSet : le pod postgres-0, sa réclamation, son nom DNS.
# 2. Trois copies : créées dans l'ordre, une à la fois.
# 3. Une copie supprimée revient avec le même nom et le même volume.
# 4. Retour à une copie, puis suppression du StatefulSet : les volumes restent,
#    et la base revient avec lui.
# 5. Une sauvegarde : un CronJob, déclenché une fois à la main.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe la boutique dans
# l'espace de noms boutique, supprimé à la fin. Durée : environ 5 minutes.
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
trap efface EXIT
etat() {
	k -n "$NS" exec postgres-0 -- psql -U postgres -tAF' ' -c \
		"SELECT (SELECT stock FROM produit WHERE id = 1), (SELECT count(*) FROM commande)" |
		awk '{printf "stock %s, %s commande(s)", $1, $2}'
}
commande() {
	k -n "$NS" exec client -- curl -s -o /dev/null -w '%{http_code}' -X POST \
		-H 'Content-Type: application/json' -d '{"produit_id":1,"quantite":1}' http://boutique/commandes
}
# l'adresse IP qu'un nom DNS donne, vue du pod client
adresse() { k -n "$NS" exec client -- sh -c "nslookup $1 2>/dev/null | awk '/^Address/ && NR>2 {print \$2}' | sort | tr '\n' ' ' | sed 's/ \$//'"; }
pods() { k -n "$NS" get pods -l app=postgres -o custom-columns='POD:.metadata.name,IP:.status.podIP,NOEUD:.spec.nodeName' --no-headers | sed 's/^/  /'; }
reclamations() { k -n "$NS" get pvc --no-headers -o custom-columns='N:.metadata.name,S:.status.phase' | sed 's/^/  /'; }
pret() { k -n "$NS" wait --for=condition=Ready "pod/$1" --timeout=300s >/dev/null; }

efface
titre "1. PostgreSQL en StatefulSet"
k apply -f ../volume/boutique.yaml -f postgres.yaml >/dev/null
until k -n "$NS" get pod postgres-0 >/dev/null 2>&1; do sleep 1; done
pret postgres-0
k -n "$NS" wait --for=condition=Available deployment/boutique --timeout=300s >/dev/null
k -n "$NS" wait --for=condition=Ready pod/client --timeout=300s >/dev/null
echo "deux moulins vendus (HTTP $(commande), $(commande)) : $(etat)"
echo "le pod et sa réclamation :"
pods
reclamations
echo "noms DNS, vus du client :"
echo "  postgres            -> $(adresse postgres.boutique.svc.cluster.local)"
echo "  postgres-0.postgres -> $(adresse postgres-0.postgres.boutique.svc.cluster.local)"

titre "2. Trois copies"
debut=$(date +%s)
k -n "$NS" scale statefulset postgres --replicas=3 >/dev/null
declare -A vu pret_a
until [ -n "${pret_a[postgres-2]:-}" ]; do
	while read -r nom etat_pret; do
		t=$(($(date +%s) - debut))
		[ -z "${vu[$nom]:-}" ] && vu[$nom]=$t
		[ "$etat_pret" = true ] && [ -z "${pret_a[$nom]:-}" ] && pret_a[$nom]=$t
	done < <(k -n "$NS" get pods -l app=postgres -o jsonpath='{range .items[*]}{.metadata.name} {.status.containerStatuses[0].ready}{"\n"}{end}')
	sleep 0.5
done
for p in postgres-1 postgres-2; do
	echo "  $p : créé à +${vu[$p]} s, prêt à +${pret_a[$p]} s"
done
pods
reclamations
echo "  postgres -> $(adresse postgres.boutique.svc.cluster.local)"
echo "le stock vu par chaque copie :"
for p in postgres-0 postgres-1 postgres-2; do
	echo "  $p : $(k -n "$NS" exec "$p" -- psql -U postgres -tAc 'SELECT stock FROM produit WHERE id = 1' 2>/dev/null || echo 'pas de table produit')"
done

titre "3. postgres-1 supprimé"
avant=$(k -n "$NS" get pod postgres-1 -o jsonpath='{.status.podIP} {.metadata.uid}')
k -n "$NS" delete pod postgres-1 >/dev/null
until [ "$(k -n "$NS" get pod postgres-1 -o jsonpath='{.metadata.uid}' 2>/dev/null)" != "${avant#* }" ] &&
	k -n "$NS" get pod postgres-1 >/dev/null 2>&1; do sleep 0.5; done
pret postgres-1
echo "  avant : postgres-1, IP ${avant% *}"
echo "  après : postgres-1, IP $(k -n "$NS" get pod postgres-1 -o jsonpath='{.status.podIP}'), réclamation $(k -n "$NS" get pod postgres-1 -o jsonpath='{.spec.volumes[0].persistentVolumeClaim.claimName}')"
echo "  postgres-1.postgres -> $(adresse postgres-1.postgres.boutique.svc.cluster.local)"

titre "4. Retour à une copie, puis plus de StatefulSet"
k -n "$NS" scale statefulset postgres --replicas=1 >/dev/null
until [ "$(k -n "$NS" get pods -l app=postgres --no-headers | wc -l)" = 1 ]; do sleep 1; done
echo "une copie :"
pods
reclamations
k -n "$NS" delete statefulset postgres >/dev/null
until [ "$(k -n "$NS" get pods -l app=postgres --no-headers 2>/dev/null | wc -l)" = 0 ]; do sleep 1; done
echo "StatefulSet supprimé ; les réclamations :"
reclamations
k apply -f postgres.yaml >/dev/null
until k -n "$NS" get pod postgres-0 >/dev/null 2>&1; do sleep 1; done
pret postgres-0
echo "StatefulSet recréé : postgres-0, $(etat)"

titre "5. Une sauvegarde"
k apply -f sauvegarde.yaml >/dev/null
echo "CronJob : $(k -n "$NS" get cronjob sauvegarde -o jsonpath='{.spec.schedule}'), déclenché une fois à la main"
k -n "$NS" create job --from=cronjob/sauvegarde maintenant >/dev/null
k -n "$NS" wait --for=condition=Complete job/maintenant --timeout=300s >/dev/null
debut=$(k -n "$NS" get job maintenant -o jsonpath='{.status.startTime}')
fin=$(k -n "$NS" get job maintenant -o jsonpath='{.status.completionTime}')
echo "Job maintenant : terminé en $(($(date -d "$fin" +%s) - $(date -d "$debut" +%s))) s"
k -n "$NS" run lecture --image=docker.io/library/busybox:1.37 --restart=Never --quiet \
	--overrides='{"spec":{"containers":[{"name":"c","image":"docker.io/library/busybox:1.37",
	"command":["sh","-c","ls /s | sed s/-[0-9-]*[.]sql/-AAAAMMJJ-HHMMSS.sql/; grep -c . /s/*.sql | sed s/^/lignes\\ :\\ /; grep Moulin /s/*.sql"],
	"volumeMounts":[{"name":"s","mountPath":"/s"}]}],
	"volumes":[{"name":"s","persistentVolumeClaim":{"claimName":"sauvegardes"}}]}}' >/dev/null
k -n "$NS" wait --for=jsonpath='{.status.phase}'=Succeeded pod/lecture --timeout=180s >/dev/null
echo "dans le volume sauvegardes :"
k -n "$NS" logs lecture | sed 's/^/  /'
