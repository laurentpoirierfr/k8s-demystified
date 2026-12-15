#!/usr/bin/env bash
# Annexe A.2 : les objets définis dans cette page du glossaire, tels que
# le labo complet les connaît (nom court, API, rangés ou non dans un espace
# de noms). Ne fait que lire.
#   make labo-complet && ./demo.sh
set -euo pipefail
cd "$(dirname "$0")"
printf '== 1. Configurer, stocker\n'
../objets.sh ConfigMap Secret PersistentVolume PersistentVolumeClaim \
	StorageClass StatefulSet

printf '\n== 2. Exposer\n'
../objets.sh Ingress IngressClass Gateway:gateway.networking.k8s.io HTTPRoute \
	Certificate IngressRoute Middleware

printf '\n== 3. Dimensionner, observer\n'
../objets.sh HorizontalPodAutoscaler VerticalPodAutoscaler ScaledObject \
	PodDisruptionBudget ServiceMonitor PrometheusRule

printf '\n== 4. Sécuriser, mailler\n'
../objets.sh ServiceAccount Role ClusterRole RoleBinding ResourceQuota \
	LimitRange NetworkPolicy:networking.k8s.io PeerAuthentication \
	VirtualService DestinationRule
