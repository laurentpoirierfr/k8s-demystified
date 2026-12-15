#!/usr/bin/env bash
# Annexe A.3 : les objets définis dans cette page du glossaire, tels que
# le labo complet les connaît (nom court, API, rangés ou non dans un espace
# de noms). Ne fait que lire.
#   make labo-complet && ./demo.sh
set -euo pipefail
cd "$(dirname "$0")"
printf '== 1. Argo CD\n'
../objets.sh Application ApplicationSet AppProject

printf '\n== 2. Flux\n'
../objets.sh GitRepository OCIRepository HelmRepository \
	Kustomization:kustomize.toolkit.fluxcd.io HelmRelease

printf '\n== 3. Secrets externes\n'
../objets.sh SecretStore ClusterSecretStore ExternalSecret VaultStaticSecret
