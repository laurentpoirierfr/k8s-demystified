#!/usr/bin/env bash
# Le plugin Helmfile d'Argo CD dans le labo complet (annexe F, chapitre V.6).
#   labo/argocd-helmfile.sh installe    ajoute le conteneur annexe au repo-server
#   labo/argocd-helmfile.sh etat        le conteneur, le plugin, ses journaux
#   labo/argocd-helmfile.sh supprime    retire le conteneur et sa ConfigMap
# Rejouable. Un nouveau `make labo-complet` qui réinstalle Argo CD l'efface :
# le relancer ensuite.
set -euo pipefail
racine=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)
# shellcheck source=/dev/null
. "$racine/versions.env"
export KUBECONFIG=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
annexe=$racine/content/docs/annexes/argocd-helmfile
rs="-n argocd deployment/argocd-repo-server"

case "${1:-}" in
installe)
	kubectl apply -f "$annexe/plugin.yaml" >/dev/null
	sed "s|HELMFILE_IMAGE|$HELMFILE_IMAGE|" "$annexe/repo-server-patch.yaml" |
		kubectl patch $rs --type strategic --patch-file /dev/stdin >/dev/null
	# la ConfigMap a pu changer sans que le Deployment change : relancer
	kubectl rollout restart $rs >/dev/null
	kubectl rollout status $rs --timeout=300s >/dev/null
	echo "plugin helmfile installé : $(kubectl get $rs -o jsonpath='{.spec.template.spec.containers[*].name}')"
	;;
etat)
	kubectl get $rs -o jsonpath='conteneurs : {.spec.template.spec.containers[*].name}{"\n"}'
	# le pod le plus récent : pendant un redémarrage, l'ancien est encore là
	pod=$(kubectl -n argocd get pods -l app.kubernetes.io/name=argocd-repo-server \
		--sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1:].metadata.name}')
	kubectl -n argocd get pod "$pod" -o jsonpath='{range .status.containerStatuses[*]}{.name} prêt : {.ready}{"\n"}{end}'
	kubectl -n argocd logs "$pod" -c helmfile --tail=4 2>&1 | cut -c1-160 || true
	;;
supprime)
	kubectl patch $rs --type strategic -p '{"spec":{"template":{"spec":{
		"containers":[{"name":"helmfile","$patch":"delete"}],
		"volumes":[{"name":"cmp-helmfile","$patch":"delete"},{"name":"cmp-tmp","$patch":"delete"}]}}}}' \
		>/dev/null 2>&1 || true
	kubectl delete -f "$annexe/plugin.yaml" --ignore-not-found >/dev/null
	kubectl rollout status $rs --timeout=300s >/dev/null
	echo "plugin helmfile retiré : $(kubectl get $rs -o jsonpath='{.spec.template.spec.containers[*].name}')"
	;;
*) echo "usage : $0 installe|etat|supprime" >&2; exit 2 ;;
esac
