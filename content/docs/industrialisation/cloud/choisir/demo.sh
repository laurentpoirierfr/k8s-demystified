#!/usr/bin/env bash
# Chapitre V.4.3 : l'inventaire du labo complet, rangé selon ce qu'un cloud
# managé reprendrait.
#   make labo-complet && ./demo.sh
#
# 1. Ce qui disparaît de vos nœuds : le plan de contrôle.
# 2. Ce qui reste dans le cluster, fourni et mis à jour par le cloud.
# 3. Ce qui reste à vous, sur tous les clouds.
# 4. Le bilan : pods et mémoire de chaque groupe.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; ne fait que lire. La mémoire
# vient de kubectl top (metrics-server). Durée : quelques secondes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh

# groupe ESPACE POD : 1 plan de contrôle, 2 modules du cloud, 3 à vous
groupe() {
	case "$1/$2" in
	kube-system/etcd-* | kube-system/kube-apiserver-* | \
		kube-system/kube-controller-manager-* | kube-system/kube-scheduler-*) echo 1 ;;
	kube-system/coredns-* | kube-system/kube-proxy-* | kube-system/metrics-server-* | \
		calico-system/* | tigera-operator/* | metallb-system/* | nfs-provisioner/*) echo 2 ;;
	*) echo 3 ;;
	esac
}
top=$(kubectl top pods -A --no-headers)
while read -r ns pod _ mem; do
	echo "$(groupe "$ns" "$pod") $ns ${mem%Mi}"
done <<<"$top" >"${inventaire:=$(mktemp)}"
trap 'rm -f "$inventaire"' EXIT
# liste N : les espaces de noms du groupe N, avec pods et mémoire
liste() {
	awk -v g="$1" '$1 == g {n[$2]++; m[$2] += $3}
		END {for (k in n) printf "  %-30s %2d pod%s %6d Mi\n", k, n[k], (n[k] > 1 ? "s" : " "), m[k]}' \
		"$inventaire" | sort
}

titre "1. Ce qui disparaît de vos nœuds : le plan de contrôle"
liste 1
titre "2. Dans le cluster, fourni et mis à jour par le cloud"
liste 2
titre "3. À vous, sur tous les clouds"
liste 3
titre "4. Le bilan"
awk '{n[$1]++; m[$1] += $3; tn++; tm += $3}
	END {
		split("plan de contrôle|modules du cloud|à vous", nom, "|")
		for (g = 1; g <= 3; g++)
			printf "  %3d pods %6d Mi  %3.0f %%  %s\n", n[g], m[g], 100 * m[g] / tm, nom[g]
		printf "  %3d pods %6d Mi  100 %%  total\n", tn, tm
	}' "$inventaire"
