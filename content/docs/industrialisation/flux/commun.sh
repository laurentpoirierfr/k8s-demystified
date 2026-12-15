# Fonctions communes aux démonstrations du chapitre V.7 (à charger par « . »).
# Gitea : le dépôt labadmin/boutique-flux ; Flux : ses objets dans
# l'espace de noms flux-system. Pas de CLI flux : kubectl seulement. Le mot
# de passe de Gitea est lu dans Vault, jamais écrit.

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
RACINE=$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)
GITEA=https://gitea.lab.internal:3000
DEPOT=labadmin/boutique-flux
NS=boutique-recette
tmp=$(mktemp -d)
kubectl -n cert-manager get secret lab-ca-secret -o jsonpath='{.data.tls\.crt}' | base64 -d >"$tmp/ca.crt"
GITEA_IP=$(dig +short gitea.lab.internal @192.168.56.20 | head -1)
GITEA_MDP=$("$RACINE/labo/labo-complet.sh" mdp gitea)
export GITEA_MDP

titre() { printf '\n== %s\n' "$1"; }
gitea() {   # gitea MÉTHODE CHEMIN [JSON]
	curl -s --cacert "$tmp/ca.crt" --resolve "gitea.lab.internal:3000:$GITEA_IP" \
		-u "labadmin:$GITEA_MDP" -X "$1" -H 'Content-Type: application/json' \
		"$GITEA/api/v1$2" ${3:+-d "$3"}
}
cat >"$tmp/askpass" <<'ASK'
#!/bin/sh
case "$1" in Username*) echo labadmin ;; *) echo "$GITEA_MDP" ;; esac
ASK
chmod +x "$tmp/askpass"
git_() {
	GIT_ASKPASS="$tmp/askpass" git -C "$tmp/depot" -c http.sslCAInfo="$tmp/ca.crt" \
		-c "http.curloptResolve=gitea.lab.internal:3000:$GITEA_IP" \
		-c user.name="Équipe boutique" -c user.email=boutique@lab.internal "$@"
}
pousse() { git_ push -q origin main 2>&1 | grep -v '^remote:' || true; }
# un dépôt neuf : la recette Kustomize et le chart du chapitre V.1
depot_neuf() {
	local src=$RACINE/content/docs/industrialisation/helm-kustomize
	gitea DELETE "/repos/$DEPOT" >/dev/null
	gitea POST /user/repos '{"name":"boutique-flux","private":true,"default_branch":"main"}' >/dev/null
	mkdir -p "$tmp/depot"
	(cd "$src" && find kustomize/base kustomize/overlays/recette helm -name '*.yaml' -o -name '*.tpl') |
		while read -r f; do mkdir -p "$tmp/depot/$(dirname "$f")" && cp "$src/$f" "$tmp/depot/$f"; done
	git -C "$tmp/depot" init -q -b main
	git_ add -A
	git_ commit -q -m "Boutique : la recette Kustomize et le chart"
	git_ remote add origin "$GITEA/$DEPOT.git"
	pousse
}
# les identifiants du dépôt et l'autorité du labo, pour Flux : un Secret
identifiants() {
	kubectl -n flux-system create secret generic depot-boutique \
		--from-literal=username=labadmin --from-literal=password="$GITEA_MDP" \
		--from-file=ca.crt="$tmp/ca.crt" --dry-run=client -o yaml | kubectl apply -f - >/dev/null
}
# ce que fait `flux reconcile` : demander une réconciliation tout de suite
reconcilie() {   # reconcilie SORTE NOM
	kubectl -n flux-system annotate "$1" "$2" --overwrite \
		reconcile.fluxcd.io/requestedAt="$(date +%s%N)" >/dev/null
}
# l'état d'un objet de Flux, en une ligne : prêt, et la révision appliquée
etat() {   # etat SORTE NOM
	kubectl -n flux-system get "$1" "$2" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status} {.status.conditions[?(@.type=="Ready")].reason} {.status.lastAppliedRevision}{.status.artifact.revision}' 2>/dev/null |
		awk '{r = $3; sub(/.*sha1:/, "", r); printf "Ready=%s (%s), révision %s", $1, $2, substr(r, 1, 7)}'
}
# attend qu'un objet de Flux soit prêt, sur ce commit
attend() {   # attend SORTE NOM COMMIT
	until kubectl -n flux-system get "$1" "$2" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status} {.status.lastAppliedRevision}{.status.artifact.revision}' 2>/dev/null |
		grep -q "^True .*$3"; do sleep 1; done
}
# la version installée d'une HelmRelease, et son état
etat_hr() {   # etat_hr NOM
	kubectl -n flux-system get helmrelease "$1" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status} {.status.conditions[?(@.type=="Ready")].reason} {.status.history[0].chartVersion}' 2>/dev/null |
		awk '{printf "Ready=%s (%s), chart %s", $1, $2, $3}'
}
nettoie_cluster() {
	kubectl -n flux-system delete helmreleases,kustomizations --all --wait=true --timeout=180s >/dev/null 2>&1
	kubectl -n flux-system delete gitrepositories,ocirepositories --all --wait=true >/dev/null 2>&1
	kubectl delete namespace "$NS" --ignore-not-found --wait=true --timeout=180s >/dev/null 2>&1
	kubectl -n flux-system delete secret depot-boutique --ignore-not-found >/dev/null 2>&1
	gitea DELETE "/repos/$DEPOT" >/dev/null 2>&1
	return 0
}
nettoie() { set +e; nettoie_cluster; rm -rf "$tmp"; }
