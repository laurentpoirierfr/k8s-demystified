#!/usr/bin/env bash
# Chapitre III.6.2 : les volumes du pod.
#   make labo-complet && ./demo.sh
#
# 1. Un emptyDir en mémoire, sous une limite de 64 Mi : 30 Mi, puis 80 Mi.
# 2. Un volume projeté : Secret, ConfigMap, downward API et jeton, dans un
#    seul dossier.
# 3. hostPath : le pod voit les fichiers du nœud.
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
etat() {
	k -n "$NS" get pod "$1" -o jsonpath='{.status.containerStatuses[0].restartCount} redémarrage, dernier arrêt : {.status.containerStatuses[0].lastState.terminated.reason}' |
		sed 's/: $/: aucun/'
}

efface
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k -n "$NS" create secret generic postgres --from-literal=password=moulin-a-cafe-1923 >/dev/null

titre "1. emptyDir en mémoire, limite de 64Mi"
k apply -f memoire.yaml >/dev/null
k -n "$NS" wait --for=condition=Ready pod/memoire --timeout=120s >/dev/null
sh_ memoire 'df -h /cache | tail -1 | awk "{print \"/cache : \" \$1 \", \" \$2}"'
echo "  écrire 30 Mi dans /cache :"
sh_ memoire 'dd if=/dev/zero of=/cache/a bs=1M count=30 2>&1 | tail -1'
echo "  $(etat memoire)"
echo "  écrire 50 Mi de plus (80 Mi au total) :"
sh_ memoire 'dd if=/dev/zero of=/cache/b bs=1M count=50 2>&1 | tail -1' || true
sleep 5
echo "  $(etat memoire)"
k -n "$NS" wait --for=condition=Ready pod/memoire --timeout=120s >/dev/null 2>&1 || true
echo "  après le redémarrage, /cache contient :"
sh_ memoire 'ls -l /cache | tail -n +2 | awk "{print \$5, \$9}"' || true

titre "2. Un volume projeté"
k apply -f projete.yaml >/dev/null
k -n "$NS" wait --for=condition=Ready pod/projete --timeout=120s >/dev/null
echo "  ls /etc/boutique :"
sh_ projete 'ls /etc/boutique | tr "\n" " "; echo'
for f in pod etiquettes limite-memoire bandeau.txt; do
	echo "  $f :"
	sh_ projete "cat /etc/boutique/$f; echo"
done
echo "  jeton : $(k -n "$NS" exec projete -- sh -c 'wc -c < /etc/boutique/jeton') octets"
echo "  variable NOEUD : $(k -n "$NS" exec projete -- sh -c 'echo $NOEUD')"
echo "  derrière les fichiers, des liens :"
sh_ projete 'ls -la /etc/boutique | awk "\$9 == \"..data\" || \$9 == \"pod\" {print \$9, \$10, \$11}"'

titre "3. hostPath : /etc du nœud"
err=$(mktemp)
if k apply -f hote.yaml >/dev/null 2>"$err"; then
	k -n "$NS" wait --for=condition=Ready pod/hote --timeout=120s >/dev/null
	echo "  le pod tourne sur : $(k -n "$NS" get pod hote -o jsonpath='{.spec.nodeName}')"
	echo "  /noeud/etc/hostname : $(k -n "$NS" exec hote -- cat /noeud/etc/hostname)"
	echo "  /noeud/etc/kubernetes :"
	sh_ hote 'ls /noeud/etc/kubernetes 2>&1 | tr "\n" " " | fold -s -w 70; echo'
	echo "  admin.conf, les clés d'administrateur du cluster : $(k -n "$NS" exec hote -- sh -c 'wc -c < /noeud/etc/kubernetes/admin.conf') octets, lisibles"
else
	echo "  refusé :"; sed 's/^/    /' "$err"
fi
