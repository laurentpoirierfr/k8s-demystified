#!/usr/bin/env bash
# Chapitre III.6.3 : droits et modes d'accès.
#   make labo-complet && ./demo.sh
#
# 1. Un Secret monté (mode 0440), lu par l'utilisateur 1000 : sans fsGroup,
#    puis avec fsGroup 2000. Et un volume NFS, avec le même fsGroup.
# 2. Une réclamation ReadWriteOnce, montée par deux pods sur deux nœuds.
# 3. Une réclamation ReadWriteOncePod, demandée par deux pods.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; tout se passe dans l'espace de
# noms boutique, supprimé à la fin. Durée : environ 3 minutes.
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
sh_() { { k -n "$NS" exec "$1" -- sh -c "$2" 2>&1 || true; } | grep -v '^command terminated' | sed 's/^/    /; s/ *$//'; }
# un pod busybox qui monte la réclamation $2 sur le nœud $3
monte() {
	k -n "$NS" run "$1" --image=docker.io/library/busybox:1.37 --overrides="{\"spec\":{
		\"nodeSelector\":{\"kubernetes.io/hostname\":\"$3\"},
		\"containers\":[{\"name\":\"shell\",\"image\":\"docker.io/library/busybox:1.37\",
			\"command\":[\"sleep\",\"infinity\"],
			\"volumeMounts\":[{\"name\":\"v\",\"mountPath\":\"/donnees\"}]}],
		\"volumes\":[{\"name\":\"v\",\"persistentVolumeClaim\":{\"claimName\":\"$2\"}}]}}" >/dev/null
}

efface
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k -n "$NS" create secret generic postgres --from-literal=password=moulin-a-cafe-1923 >/dev/null

titre "1. Lire un Secret monté, sous l'utilisateur 1000"
k apply -f droits.yaml >/dev/null
k -n "$NS" wait --for=condition=Ready pod/sans-groupe pod/avec-groupe --timeout=120s >/dev/null
for p in sans-groupe avec-groupe; do
	echo "  $p : $(k -n "$NS" exec $p -- id)"
	sh_ $p 'ls -lnL /secret/password | awk "{print \$1, \"propriétaire\", \$3, \"groupe\", \$4}"'
	sh_ $p 'cat /secret/password >/dev/null && echo "lecture : ok"'
done
echo "  le volume NFS, avec fsGroup 2000 :"
sh_ avec-groupe 'ls -ldn /nfs | awk "{print \$1, \"propriétaire\", \$3, \"groupe\", \$4}"'
sh_ avec-groupe 'touch /nfs/facture && ls -ln /nfs/facture | awk "{print \"fichier créé :\", \$1, \"propriétaire\", \$3, \"groupe\", \$4}"'

titre "2. ReadWriteOnce, deux pods sur deux nœuds"
k apply -f modes.yaml >/dev/null
monte a une-fois node01
monte b une-fois node02
k -n "$NS" wait --for=condition=Ready pod/a pod/b --timeout=120s >/dev/null
k -n "$NS" get pods a b -o custom-columns='POD:.metadata.name,NOEUD:.spec.nodeName,ETAT:.status.phase' | sed 's/^/  /'
k -n "$NS" exec a -- sh -c 'echo "écrit par a" > /donnees/note'
echo "  b lit ce que a a écrit : $(k -n "$NS" exec b -- cat /donnees/note)"

titre "3. ReadWriteOncePod, deux pods"
monte c un-pod node01
k -n "$NS" wait --for=condition=Ready pod/c --timeout=120s >/dev/null
monte d un-pod node01
sleep 15
k -n "$NS" get pods c d -o custom-columns='POD:.metadata.name,NOEUD:.spec.nodeName,ETAT:.status.phase' | sed 's/^/  /'
k -n "$NS" get events --field-selector involvedObject.name=d -o jsonpath='{range .items[*]}{.reason}: {.message}{"\n"}{end}' |
	grep -v '^Scheduled' | head -2 | fold -s -w 74 | sed 's/^/    /; s/ *$//'
