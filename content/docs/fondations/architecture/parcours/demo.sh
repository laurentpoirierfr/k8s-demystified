#!/usr/bin/env bash
# Chapitre II.1.3 : le parcours d'un pod, et ce qui se passe quand une pièce
# manque.
#   make labo && ./demo.sh
#
# 1. La création d'un pod, étape par étape, horodatée.
# 2. Sans planificateur : le pod attend, sans nœud.
# 3. Sans kubelet sur un nœud : le nœud passe NotReady ; ses conteneurs tournent.
# 4. Sans serveur d'API : kubectl échoue ; la boutique répond toujours.
#
# Les composants arrêtés sont remis en route à la fin, quoi qu'il arrive.
# Le labo met environ une minute à s'en remettre.
set -euo pipefail
cd "$(dirname "$0")"

CTX=${CTX:-k8s-demystified}
CP=${CP:-k8s-demystified}
NOEUD=${NOEUD:-k8s-demystified-m02}
NS=demo-parcours
IMAGE=ghcr.io/laurentpoirierfr/boutique:0.1.0
k() { kubectl --context "$CTX" "$@"; }
sur() { local n=$1; shift; minikube -p "$CTX" ssh -n "$n" -- "$@" | tr -d '\r'; }
ms() { echo $((($(date +%s%N) - $1) / 1000000)); }
titre() { printf '\n== %s\n' "$1"; }

remet() {
	sur "$CP" "sudo sh -c 'for f in kube-scheduler kube-apiserver; do [ -f /tmp/\$f.yaml ] && mv /tmp/\$f.yaml /etc/kubernetes/manifests/; done; true'" >/dev/null 2>&1 || true
	sur "$NOEUD" "sudo systemctl start kubelet" >/dev/null 2>&1 || true
	for _ in $(seq 1 90); do k get --raw /readyz >/dev/null 2>&1 && break; sleep 2; done
	k delete namespace "$NS" --wait=false >/dev/null 2>&1 || true
}
trap remet EXIT

k delete namespace "$NS" --wait=true >/dev/null 2>&1 || true
k create namespace "$NS" >/dev/null

titre "1. La création d'un pod, horodatée"
# relève l'état du pod en continu, et note l'instant de chaque changement
debut=$(date +%s%N)
k -n "$NS" run p1 --image="$IMAGE" --env=PGHOST=127.0.0.1 >/dev/null
avant=""
while :; do
	etat=$(k -n "$NS" get pod p1 -o jsonpath='{.spec.nodeName}|{.status.phase}|{.status.containerStatuses[0].state}' 2>/dev/null || true)
	noeud=${etat%%|*}; reste=${etat#*|}; phase=${reste%%|*}; cont=${reste#*|}
	cont=$(echo "$cont" | sed -E 's/^\{"([a-z]+)".*/\1/')
	ligne="nœud=${noeud:-(aucun)}  phase=${phase:-(aucune)}  conteneur=${cont:-(aucun)}"
	if [ "$ligne" != "$avant" ]; then
		printf '  %5d ms  %s\n' "$(ms "$debut")" "$ligne"
		avant=$ligne
	fi
	[ "$cont" = running ] && break
	sleep 0.02
done
echo "événements du pod :"
k -n "$NS" get events --field-selector involvedObject.name=p1 --sort-by=.metadata.creationTimestamp \
	-o custom-columns='SOURCE:.source.component,RAISON:.reason' --no-headers |
	awk '{printf "  %-18s %s\n", (($1 == "<none>" || $1 == "default-scheduler") ? "planificateur" : $1), $2}'

titre "2. Sans planificateur"
sur "$CP" "sudo mv /etc/kubernetes/manifests/kube-scheduler.yaml /tmp/" >/dev/null
until ! k -n kube-system get pod "kube-scheduler-$CP" >/dev/null 2>&1; do sleep 1; done
echo "planificateur arrêté"
k -n "$NS" run p2 --image="$IMAGE" --env=PGHOST=127.0.0.1 >/dev/null
sleep 20
place=$(k -n "$NS" get pod p2 -o jsonpath='{.spec.nodeName}')
echo "20 s plus tard : p2 est $(k -n "$NS" get pod p2 -o jsonpath='{.status.phase}'), nœud : ${place:-(aucun)}"
debut=$(date +%s%N)
sur "$CP" "sudo mv /tmp/kube-scheduler.yaml /etc/kubernetes/manifests/" >/dev/null
until [ -n "$(k -n "$NS" get pod p2 -o jsonpath='{.spec.nodeName}')" ]; do sleep 0.2; done
echo "planificateur remis : p2 placé sur $(k -n "$NS" get pod p2 -o jsonpath='{.spec.nodeName}') $(ms "$debut") ms plus tard"

titre "3. Sans kubelet sur $NOEUD"
k -n "$NS" run p3 --image="$IMAGE" --env=PGHOST=127.0.0.1 \
	--overrides="{\"spec\":{\"nodeName\":\"$NOEUD\"}}" >/dev/null
k -n "$NS" wait --for=condition=Ready pod/p3 --timeout=120s >/dev/null 2>&1 ||
	k -n "$NS" wait --for=jsonpath='{.status.phase}'=Running pod/p3 --timeout=60s >/dev/null
ip=$(k -n "$NS" get pod p3 -o jsonpath='{.status.podIP}')
debut=$(date +%s%N)
sur "$NOEUD" "sudo systemctl stop kubelet" >/dev/null
echo "kubelet arrêté sur $NOEUD"
until [ "$(k get node "$NOEUD" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')" != True ]; do sleep 1; done
echo "nœud déclaré $(k get node "$NOEUD" --no-headers | awk '{print $2}') au bout de $(($(ms "$debut") / 1000)) s"
echo "le conteneur de p3 tourne-t-il encore ? $(sur "$NOEUD" "sudo crictl ps --name p3 -q" | grep -q . && echo oui || echo non)"
echo "répond-il ? $(sur "$NOEUD" "curl -s --max-time 2 http://$ip:8080/" | grep -q boutique && echo oui || echo non)"
sur "$NOEUD" "sudo systemctl start kubelet" >/dev/null
until [ "$(k get node "$NOEUD" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')" = True ]; do sleep 1; done
echo "kubelet relancé : nœud de nouveau Ready"

titre "4. Sans serveur d'API"
sur "$CP" "sudo mv /etc/kubernetes/manifests/kube-apiserver.yaml /tmp/" >/dev/null
until ! k get --raw /readyz >/dev/null 2>&1; do sleep 1; done
echo "\$ kubectl get pods"
{ k -n "$NS" get pods 2>&1 || true; } | grep -m1 -o 'The connection to the server [^ ]* was refused' |
	sed -E 's/[0-9]{1,3}(\.[0-9]{1,3}){3}/<ip>/' || true
echo "la boutique p3 répond-elle ? $(sur "$NOEUD" "curl -s --max-time 2 http://$ip:8080/" | grep -q boutique && echo oui || echo non)"
debut=$(date +%s%N)
sur "$CP" "sudo mv /tmp/kube-apiserver.yaml /etc/kubernetes/manifests/" >/dev/null
until k get --raw /readyz >/dev/null 2>&1; do sleep 1; done
echo "serveur d'API remis : de nouveau joignable $(($(ms "$debut") / 1000)) s plus tard"
