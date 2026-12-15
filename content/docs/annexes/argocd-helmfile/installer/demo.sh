#!/usr/bin/env bash
# Annexe F.1 : installer le plugin Helmfile d'Argo CD dans le labo complet.
#   make labo-complet && ./demo.sh
#
# 1. Le repo-server avant : un conteneur.
# 2. L'installation (labo/argocd-helmfile.sh installe).
# 3. Le conteneur helmfile : son image, son utilisateur, ses outils, sa
#    configuration, et le socket où Argo CD le trouve.
#
# Labo complet par défaut (KUBECONFIG_LABO). Laisse le plugin installé
# (labo/argocd-helmfile.sh supprime le retire). Durée : 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"
racine=$(git rev-parse --show-toplevel)
export KUBECONFIG=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
titre() { printf '\n== %s\n' "$1"; }
conteneurs() {
	kubectl -n argocd get deploy argocd-repo-server \
		-o jsonpath='{range .spec.template.spec.containers[*]}  {.name} {.image}{"\n"}{end}' |
		sed -E 's/@sha256:(.{12}).*/@sha256:\1…/'
}

"$racine/labo/argocd-helmfile.sh" supprime >/dev/null

titre "1. Le repo-server, avant"
conteneurs

titre "2. L'installation"
echo "\$ labo/argocd-helmfile.sh installe"
"$racine/labo/argocd-helmfile.sh" installe | sed 's/^/  /'
conteneurs

titre "3. Le conteneur helmfile"
pod=$(kubectl -n argocd get pods -l app.kubernetes.io/name=argocd-repo-server \
	--field-selector=status.phase=Running --sort-by=.metadata.creationTimestamp \
	-o jsonpath='{.items[-1:].metadata.name}')
x() { kubectl -n argocd exec "$pod" -c helmfile -- "$@"; }
echo "  utilisateur : $(x id)"
echo "  $(x helmfile --version | sed 's/version //') ; helm $(x helm version --short)"
echo "  \$ cat /home/argocd/cmp-server/config/plugin.yaml"
x cat /home/argocd/cmp-server/config/plugin.yaml | sed 's/^/    /'
echo "  \$ ls /home/argocd/cmp-server/plugins"
x ls /home/argocd/cmp-server/plugins | sed 's/^/    /'
