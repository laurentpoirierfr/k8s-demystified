#!/usr/bin/env bash
# Chapitre III.1.2 : ce que protège un Secret, et ce qu'il ne protège pas.
#   make labo && make labo-complet && ./demo.sh
#
# 1. Le Secret vu par l'API : du base64, pas du chiffrement.
# 2. Qui peut le lire : le droit « get secrets »… ou celui de créer un pod.
# 3. Dans etcd : en clair dans le labo léger, chiffré dans le labo complet.
#
# Labo complet (KUBECONFIG_LABO) pour 1 et 2 ; les deux labos pour 3.
# Installe ../configmap/config.yaml, boutique.yaml et droits.yaml dans
# l'espace de noms boutique, supprimé à la fin, dans les deux labos.
# Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
CTX_LEGER=${CTX_LEGER:-k8s-demystified}
NS=boutique
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
kl() { kubectl --context "$CTX_LEGER" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	kl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1 && ! kl get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
# lit la valeur brute d'un Secret dans etcd : commande kubectl (k ou kl),
# pod etcd, dossier des certificats d'etcd
etcd_brut() {
	"$1" -n kube-system exec "$2" -- etcdctl --endpoints=https://127.0.0.1:2379 \
		--cacert="$3/ca.crt" --cert="$3/server.crt" --key="$3/server.key" \
		get /registry/secrets/$NS/postgres --print-value-only
}
montre_etcd() { # nom du labo, puis les arguments d'etcd_brut
	local nom=$1 brut
	shift
	brut=$(etcd_brut "$@" | head -c 2000 | tr -c '[:print:]' '.')
	echo "$nom :"
	echo "  ${brut:0:48}"
	if grep -q "moulin-a-cafe-1923" <<<"$brut"; then
		echo "  le mot de passe y est lisible : oui"
	else
		echo "  le mot de passe y est lisible : non"
	fi
}
trap efface EXIT
efface
k apply -f ../configmap/boutique.yaml -f ../configmap/config.yaml -f droits.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment/postgres deployment/boutique --timeout=300s >/dev/null

titre "1. Le Secret, vu par l'API"
v=$(k -n "$NS" get secret postgres -o jsonpath='{.data.password}')
echo "data.password : $v"
echo "base64 -d     : $(base64 -d <<<"$v")"

titre "2. Qui peut le lire"
for sa in lecteur deployeur; do
	for droit in "get secrets" "get configmaps" "create pods"; do
		r=$(k -n "$NS" auth can-i $droit --as="system:serviceaccount:$NS:$sa" 2>/dev/null || true)
		printf '  %-10s %-15s %s\n' "$sa" "$droit" "$r"
	done
done
echo "deployeur crée un pod qui affiche le Secret :"
d() { k -n "$NS" --as="system:serviceaccount:$NS:deployeur" "$@"; }
d run curieux --restart=Never --image=docker.io/library/busybox:1.37 --overrides='{
  "spec": {"containers": [{"name": "curieux", "image": "docker.io/library/busybox:1.37",
    "command": ["sh", "-c", "echo mot de passe : $MDP"],
    "env": [{"name": "MDP", "valueFrom": {"secretKeyRef": {"name": "postgres", "key": "password"}}}]}]}}' >/dev/null
d wait --for=jsonpath='{.status.phase}'=Succeeded pod/curieux --timeout=120s >/dev/null
echo "  $(d logs curieux)"

titre "3. Dans etcd"
echo "le début de la valeur stockée (en points : les octets non imprimables)"
kl apply -f ../configmap/boutique.yaml -f ../configmap/config.yaml >/dev/null
montre_etcd "labo léger (minikube)" kl "etcd-$CTX_LEGER" /var/lib/minikube/certs/etcd
montre_etcd "labo complet (kubeadm, KMS Vault)" k etcd-controlplane /etc/kubernetes/pki/etcd
