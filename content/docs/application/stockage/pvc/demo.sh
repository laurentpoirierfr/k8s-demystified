#!/usr/bin/env bash
# Chapitre III.2.2 : la réclamation, le volume, et la classe.
#   make labo-complet && ./demo.sh
#
# 1. Les classes de stockage du labo.
# 2. Une réclamation (PVC) : le provisionneur crée le volume (PV) qui la sert.
# 3. La taille demandée : une promesse, que NFS ne fait pas respecter.
# 4. La réclamation supprimée : reclaimPolicy Delete, puis Retain.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; travaille dans l'espace de
# noms boutique, supprimé à la fin avec la classe nfs-conserve, ses volumes,
# et les dossiers laissés sur le serveur NFS. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
NS=boutique
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
	k delete storageclass nfs-conserve --ignore-not-found >/dev/null
	k get pv -o jsonpath='{range .items[?(@.spec.storageClassName=="nfs-conserve")]}{.metadata.name}{"\n"}{end}' |
		while read -r pv; do k delete pv "$pv" --wait=false >/dev/null; done
}
# les dossiers que cette page laisse sur le serveur NFS, archives comprises
menage() {
	k -n "$NS" exec serveur-nfs -- sh -c \
		'rm -rf /partage/boutique-catalogue-* /partage/boutique-factures-* /partage/archived-boutique-catalogue-*' \
		>/dev/null 2>&1 || true
}
trap 'menage; efface' EXIT
# lance une commande dans un pod qui monte la réclamation $1, et l'affiche
dans_volume() {
	local pod="essai-$RANDOM"
	k -n "$NS" run "$pod" --image=docker.io/library/busybox:1.37 --restart=Never --quiet \
		--overrides='{"spec":{"containers":[{"name":"c","image":"docker.io/library/busybox:1.37",
		"command":["sh","-c","'"$2"'"],"volumeMounts":[{"name":"v","mountPath":"/data"}]}],
		"volumes":[{"name":"v","persistentVolumeClaim":{"claimName":"'"$1"'"}}]}}' >/dev/null
	k -n "$NS" wait --for=jsonpath='{.status.phase}'=Succeeded "pod/$pod" --timeout=180s >/dev/null
	k -n "$NS" logs "$pod" | sed 's/^/  /'
	k -n "$NS" delete pod "$pod" --wait=false >/dev/null
}
# ce que voit le serveur NFS : les dossiers des volumes de cette page
serveur() { k -n "$NS" exec serveur-nfs -- ls /partage | grep -E "boutique-(catalogue|factures)" | sed -E 's/-pvc-[0-9a-f-]+$/-pvc-…/; s/^/  /'; }
pvc() { k -n "$NS" get pvc "$1" -o jsonpath='{.status.phase} {.spec.volumeName}'; }
pv_etat() { k get pv "$1" -o jsonpath='{.status.phase}' 2>/dev/null || echo "supprimé"; }
court() { echo "$1" | cut -c1-12; }

efface
k create namespace "$NS" >/dev/null
k apply -f serveur-nfs.yaml >/dev/null
k -n "$NS" wait --for=condition=Ready pod/serveur-nfs --timeout=180s >/dev/null
menage

titre "1. Les classes de stockage du labo"
k get storageclass -o custom-columns='NOM:.metadata.name,RECUPERATION:.reclaimPolicy,LIAISON:.volumeBindingMode,EXTENSION:.allowVolumeExpansion' |
	sed 's/^/  /'
echo "  par défaut : $(k get storageclass -o jsonpath='{range .items[?(@.metadata.annotations.storageclass\.kubernetes\.io/is-default-class=="true")]}{.metadata.name}{end}')"

titre "2. Une réclamation"
debut=$(date +%s%N)
k apply -f reclamation.yaml >/dev/null
until [ "$(k -n "$NS" get pvc catalogue -o jsonpath='{.status.phase}')" = Bound ]; do sleep 0.2; done
fin=$(date +%s%N)
set -- $(pvc catalogue)
pv=$2
echo "réclamation catalogue : $1 en $(((fin - debut) / 1000000)) ms, au volume $(court "$pv")…"
echo "le volume : $(k get pv "$pv" -o jsonpath='{.spec.capacity.storage}, {.spec.storageClassName}, récupération {.spec.persistentVolumeReclaimPolicy}')"
echo "  nfs : $(k get pv "$pv" -o jsonpath='{.spec.nfs.server}:{.spec.nfs.path}' | sed -E 's/-pvc-[0-9a-f-]+$/-pvc-…/')"
k -n "$NS" wait --for=condition=Ready pod/serveur-nfs --timeout=180s >/dev/null
echo "sur le serveur NFS :"
serveur

titre "3. La taille demandée"
echo "on écrit 300 Mo dans les 100 Mi demandés :"
dans_volume catalogue 'dd if=/dev/zero of=/data/gros bs=1M count=300 2>&1 | tail -1; du -sh /data/gros; df -h /data | tail -1'

titre "4a. La réclamation supprimée, reclaimPolicy: Delete"
k -n "$NS" delete pvc catalogue >/dev/null
until [ "$(pv_etat "$pv")" = supprimé ]; do sleep 0.5; done
echo "le volume $(court "$pv")… : $(pv_etat "$pv")"
echo "sur le serveur NFS (archiveOnDelete de la classe) :"
serveur

titre "4b. La réclamation supprimée, reclaimPolicy: Retain"
k apply -f conserve.yaml >/dev/null
until [ "$(k -n "$NS" get pvc factures -o jsonpath='{.status.phase}')" = Bound ]; do sleep 0.2; done
ancien=$(k -n "$NS" get pvc factures -o jsonpath='{.spec.volumeName}')
echo "réclamation factures, on y écrit une facture :"
dans_volume factures 'echo facture 0001 : 2 moulins > /data/facture-0001.txt; ls /data'
k -n "$NS" delete pvc factures >/dev/null
sleep 3
echo "réclamation supprimée ; le volume $(court "$ancien")… : $(pv_etat "$ancien")"
k apply -f conserve.yaml >/dev/null
until [ "$(k -n "$NS" get pvc factures -o jsonpath='{.status.phase}')" = Bound ]; do sleep 0.2; done
nouveau=$(k -n "$NS" get pvc factures -o jsonpath='{.spec.volumeName}')
echo "même réclamation recréée : volume $(court "$nouveau")…, et son contenu :"
dans_volume factures "ls /data | grep . || echo '(vide)'"
echo "pour retrouver l'ancien : on libère le volume, et on le désigne par son nom"
k -n "$NS" delete pvc factures >/dev/null
k patch pv "$ancien" --type=json -p '[{"op":"remove","path":"/spec/claimRef"}]' >/dev/null
echo "  volume $(court "$ancien")… : $(pv_etat "$ancien")"
sed "s/storage: 100Mi/storage: 100Mi\n  volumeName: $ancien/" conserve.yaml | k apply -f - >/dev/null
until [ "$(k -n "$NS" get pvc factures -o jsonpath='{.status.phase}')" = Bound ]; do sleep 0.2; done
echo "  réclamation factures : $(pvc factures | cut -c1-19)…"
dans_volume factures 'cat /data/facture-0001.txt'
