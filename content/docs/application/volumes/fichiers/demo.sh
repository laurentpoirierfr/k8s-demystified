#!/usr/bin/env bash
# Chapitre III.6.1 : les fichiers d'un conteneur.
#   make labo-complet && ./demo.sh
#
# 1. La couche d'écriture : un fichier écrit dans le conteneur, puis le
#    conteneur redémarre.
# 2. readOnlyRootFilesystem : la racine fermée, /tmp ouvert par un emptyDir.
# 3. PostgreSQL, racine en lecture seule : ce qu'il écrit hors de ses
#    données, et deux emptyDir pour le réparer.
# 4. La boutique, racine en lecture seule.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; tout se passe dans l'espace de
# noms boutique, supprimé à la fin. Durée : environ 4 minutes.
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
restarts() { k -n "$NS" get pod "$1" -o jsonpath='{.status.containerStatuses[0].restartCount}'; }

efface
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done

titre "1. La couche d'écriture"
k -n "$NS" run ecrit --image=docker.io/library/busybox:1.37 -- \
	sh -c 'trap "exit 0" TERM; sleep infinity & wait' >/dev/null
k -n "$NS" wait --for=condition=Ready pod/ecrit --timeout=120s >/dev/null
echo "  la racine du conteneur :"
sh_ ecrit 'grep " / " /proc/mounts | cut -d" " -f1-3'
echo "  écrire /etc/note, puis le relire :"
sh_ ecrit 'echo "écrit à $(date +%T)" > /etc/note && cat /etc/note'
echo "  le conteneur s'arrête (SIGTERM au processus 1), le kubelet le relance"
k -n "$NS" exec ecrit -- kill 1
until [ "$(restarts ecrit)" = 1 ]; do sleep 1; done
k -n "$NS" wait --for=condition=Ready pod/ecrit --timeout=120s >/dev/null
echo "  même pod, redémarrages : $(restarts ecrit) ; /etc/note :"
sh_ ecrit 'cat /etc/note'

titre "2. readOnlyRootFilesystem"
k apply -f lecture-seule.yaml >/dev/null
k -n "$NS" wait --for=condition=Ready pod/lecture-seule --timeout=120s >/dev/null
echo "  écrire /etc/note :"
sh_ lecture-seule 'echo x > /etc/note'
echo "  écrire /tmp/note (un emptyDir) :"
sh_ lecture-seule 'echo x > /tmp/note && echo "ok : $(ls -l /tmp/note | cut -c1-10)"'
echo "  les montages, et leur mode (ro : lecture seule, rw : lecture et écriture) :"
sh_ lecture-seule 'grep -E " (/|/tmp) " /proc/mounts | cut -d" " -f2,4 | cut -d, -f1'

titre "3. PostgreSQL, racine en lecture seule"
k apply -f ../../ressources/boutique.yaml -f ../../stockage/volume/postgres-pvc.yaml >/dev/null
k -n "$NS" rollout status deployment/postgres --timeout=300s >/dev/null
k -n "$NS" patch deployment postgres --type=json -p '[{"op":"add",
	"path":"/spec/template/spec/containers/0/securityContext",
	"value":{"readOnlyRootFilesystem":true}}]' >/dev/null
sleep 45
p=$(k -n "$NS" get pods -l app=postgres --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1:].metadata.name}')
k -n "$NS" get pod "$p" -o jsonpath='  {.status.containerStatuses[0].ready} prêt, {.status.containerStatuses[0].restartCount} redémarrages{"\n"}' |
	sed 's/false prêt/pas prêt/; s/true prêt/prêt/'
echo "  son journal :"
k -n "$NS" logs "$p" --tail=20 2>/dev/null | grep -iE "read-only|FATAL|could not" | sed -E 's/^[0-9-]+ [0-9:.]+ UTC \[[0-9]+\] //' |
	sort -u | head -3 | fold -s -w 72 | sed 's/^/    /; s/ *$//'
echo "  avec deux emptyDir, /run/postgresql et /tmp :"
k apply -f postgres-lecture-seule.yaml >/dev/null
k -n "$NS" rollout status deployment/postgres --timeout=300s >/dev/null
p=$(k -n "$NS" get pods -l app=postgres -o jsonpath='{.items[0].metadata.name}')
k -n "$NS" get pod "$p" -o jsonpath='  {.metadata.name} : prêt {.status.containerStatuses[0].ready}, {.status.containerStatuses[0].restartCount} redémarrage{"\n"}'

titre "4. La boutique, racine en lecture seule"
k -n "$NS" patch deployment boutique --type=json -p '[{"op":"add",
	"path":"/spec/template/spec/containers/0/securityContext",
	"value":{"readOnlyRootFilesystem":true}}]' >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
until [ "$(k -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 2 ]; do sleep 1; done
k -n "$NS" get pods -l app=boutique -o jsonpath='{range .items[*]}  {.metadata.name} : prêt {.status.containerStatuses[0].ready}, {.status.containerStatuses[0].restartCount} redémarrage{"\n"}{end}'
