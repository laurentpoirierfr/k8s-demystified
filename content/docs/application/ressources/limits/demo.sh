#!/usr/bin/env bash
# Chapitre III.5.2 : plafonner, les limits.
#   make labo-complet && ./demo.sh
#
# Une seule copie de la boutique, appelée depuis le pod client.
# A. Processeur : le même calcul (GET /calcul, un million de tours), sous une
#    limite de 1, puis de 0,2, puis de 0,1 processeur.
# B. Mémoire : la boutique retient 30 Mi de plus à chaque appel (POST
#    /memoire), sous une limite de 128 Mi.
# C. Les classes de QoS, selon les requests et les limits.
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
pod() { k -n "$NS" get pods -l app=boutique --field-selector=status.phase=Running -o jsonpath='{.items[0].metadata.name}'; }
ip() { k -n "$NS" get pod "$(pod)" -o jsonpath='{.status.podIP}'; }
appel() { k -n "$NS" exec client -- curl -s --max-time 60 "$@" 2>/dev/null || echo "(pas de réponse)"; }
# change les ressources, attend la nouvelle copie
ressources() {
	k -n "$NS" set resources deployment/boutique "$@" >/dev/null
	k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
	until [ "$(k -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 1 ]; do sleep 1; done
}
qos() { k -n "$NS" get pod "$(pod)" -o jsonpath='{.status.qosClass}'; }

efface
k create namespace "$NS" --save-config >/dev/null
until k -n "$NS" get serviceaccount default >/dev/null 2>&1; do sleep 1; done
k apply -f ../boutique.yaml -f ../../stockage/volume/postgres-pvc.yaml >/dev/null
k -n "$NS" scale deployment/boutique --replicas=1 >/dev/null
k -n "$NS" rollout status deployment/boutique --timeout=300s >/dev/null
k -n "$NS" wait --for=condition=Ready pod/client --timeout=300s >/dev/null
until [ "$(k -n "$NS" get pods -l app=boutique --no-headers | wc -l)" = 1 ]; do sleep 1; done

titre "A. Processeur : GET /calcul?n=1000000, trois appels par limite"
for limite in 1 200m 100m; do
	[ "$limite" = 1 ] || ressources --limits=cpu=$limite
	adr=$(ip)
	appel "http://$adr:8080/calcul?n=1000000" >/dev/null   # mise en route
	printf '  limite %-5s :' "$limite"
	for _ in 1 2 3; do
		printf ' %s ms' "$(appel "http://$adr:8080/calcul?n=1000000" | sed -E 's/.*"duree_ms":([0-9]+).*/\1/')"
	done
	echo
done
echo "  la copie a-t-elle redémarré ? $(k -n "$NS" get pod "$(pod)" -o jsonpath='{.status.containerStatuses[0].restartCount}') redémarrage"

titre "B. Mémoire : limite de 128Mi, 30 Mi de plus à chaque appel"
ressources --limits=cpu=1
p=$(pod); adr=$(ip)
for i in 1 2 3 4 5; do
	echo "  appel $i : $(appel -X POST "http://$adr:8080/memoire?mo=30")"
done
sleep 5
k -n "$NS" get pod "$p" -o jsonpath='  {.metadata.name} : {.status.containerStatuses[0].restartCount} redémarrage, arrêt : {.status.containerStatuses[0].lastState.terminated.reason}, code {.status.containerStatuses[0].lastState.terminated.exitCode}{"\n"}'
echo "  après le redémarrage : $(appel -X POST "http://$adr:8080/memoire?mo=30")"

titre "C. Les classes de QoS"
echo "  requests 100m/64Mi, limits 1/128Mi : $(qos)"
ressources --requests=cpu=200m,memory=128Mi --limits=cpu=200m,memory=128Mi
echo "  requests = limits (200m/128Mi)     : $(qos)"
echo "  postgres, ni requests ni limits     : $(k -n "$NS" get pods -l app=postgres -o jsonpath='{.items[0].status.qosClass}')"
