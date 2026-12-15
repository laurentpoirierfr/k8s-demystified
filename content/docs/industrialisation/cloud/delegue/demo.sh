#!/usr/bin/env bash
# Chapitre V.4.1 : ce que l'on fait soi-même dans un cluster kubeadm, et
# qu'un cloud managé reprend.
#   make labo-complet && ./demo.sh
#
# 1. Le plan de contrôle : ses pods, ses manifestes, etcd.
# 2. Les certificats et leur date d'expiration.
# 3. La mise à jour : ce que propose kubeadm.
# 4. Les modules que le labo installe lui-même.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; lit le plan de contrôle par
# vagrant ssh, sans rien changer. Durée : moins d'une minute.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh

titre "1. Le plan de contrôle du labo"
kubectl get nodes -o custom-columns='NŒUD:.metadata.name,VERSION:.status.nodeInfo.kubeletVersion' \
	| sed 's/^/  /'
echo "  pods du plan de contrôle (kube-system, tier=control-plane) :"
kubectl -n kube-system get pods -l tier=control-plane \
	-o custom-columns='NOM:.metadata.name,NŒUD:.spec.nodeName' --no-headers | sed 's/^/    /'
echo "  manifestes statiques (/etc/kubernetes/manifests) :"
sur_controlplane 'sudo ls /etc/kubernetes/manifests' | sed 's/^/    /'
echo "  données d'etcd : $(sur_controlplane 'sudo du -sh /var/lib/etcd' | cut -f1)"

titre "2. Les certificats"
certs=$(sur_controlplane 'sudo kubeadm certs check-expiration 2>/dev/null')
awk '/^CERTIFICATE AUTHORITY/ {ac = 1; next}
     /^(apiserver|etcd-server|admin.conf) / && !ac {printf "  %-12s expire le %s %s %s, dans %s\n", $1, $2, $3, $4, $7}
     /^ca / && ac {printf "  %-12s autorité, expire le %s %s %s, dans %s\n", $1, $2, $3, $4, $7}' <<<"$certs"
echo "  certificats valables un an : $(awk '/^CERTIFICATE  / {t = 1; next}
	t && /^$/ {exit} t' <<<"$certs" | wc -l)"

titre "3. La mise à jour"
plan=$(sur_controlplane 'sudo kubeadm upgrade plan 2>/dev/null')
awk '/^COMPONENT/ {t = 1} t && /^$/ {t = 0; print ""} t {print "  " $0}' <<<"$plan" |
	sed '$d'
grep -o 'kubeadm upgrade apply v[0-9.]*' <<<"$plan" | sed 's/^/  à lancer : /'

titre "4. Les modules installés par le labo"
for m in "calico-system:réseau des pods (CNI)" "metallb-system:adresses LoadBalancer" \
	"nfs-provisioner:volumes persistants" "external-dns:noms DNS" \
	"kube-system -l k8s-app=metrics-server:métriques (kubectl top)"; do
	ns=${m%%:*}
	n=$(eval kubectl -n "$ns" get pods --no-headers | wc -l)
	printf '  %-16s %2d pod%s  %s\n' "${ns%% *}" "$n" "$([ "$n" -gt 1 ] && echo s || echo ' ')" "${m#*:}"
done
