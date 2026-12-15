# Fonctions communes aux démonstrations du chapitre V.6 (à charger par « . »).
# Gitea : le dépôt labadmin/boutique-helmfile ; Argo CD : une Application par
# environnement, rendue par le plugin helmfile (annexe F). Le mot de passe de
# Gitea est lu dans Vault, jamais écrit.

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
RACINE=$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)
GITEA=https://gitea.lab.internal:3000
DEPOT=labadmin/boutique-helmfile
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
# l'état d'une Application, en une ligne
etat() {   # etat APPLICATION
	kubectl -n argocd get application "$1" -o jsonpath='{.status.sync.status} {.status.health.status} {.status.sync.revision}' 2>/dev/null |
		awk '{printf "%s, %s, révision %s", $1, $2, substr($3, 1, 7)}'
}
attend() {   # attend APPLICATION COMMIT : synchronisée et saine, sur ce commit
	until [ "$(kubectl -n argocd get application "$1" \
		-o jsonpath='{.status.sync.status}/{.status.health.status}/{.status.sync.revision}' 2>/dev/null)" = "Synced/Healthy/$2" ]; do
		sleep 1
	done
}
rafraichit() {   # ce que ferait un webhook de Gitea
	kubectl -n argocd annotate application "$1" argocd.argoproj.io/refresh=normal --overwrite >/dev/null
}
# un dépôt neuf : le helmfile du chapitre V.2 et le chart du chapitre V.1,
# rangés comme dans le livre (le helmfile cite ../helm-kustomize/helm/)
depot_neuf() {
	local src=$RACINE/content/docs/industrialisation
	gitea DELETE "/repos/$DEPOT" >/dev/null
	gitea POST /user/repos '{"name":"boutique-helmfile","private":true,"default_branch":"main"}' >/dev/null
	mkdir -p "$tmp/depot/helmfile" "$tmp/depot/helm-kustomize"
	# les fichiers YAML seulement, sans les pages ni les scripts du livre
	(cd "$src" && find helmfile helm-kustomize/helm -name '*.yaml' -o -name '*.gotmpl' -o -name '*.tpl') |
		while read -r f; do
			case "$f" in helmfile/*/*.yaml | helmfile/*.gotmpl | helm-kustomize/*) ;; *) continue ;; esac
			mkdir -p "$tmp/depot/$(dirname "$f")" && cp "$src/$f" "$tmp/depot/$f"
		done
	git -C "$tmp/depot" init -q -b main
	git_ add -A
	git_ commit -q -m "Boutique : le helmfile et son chart"
	git_ remote add origin "$GITEA/$DEPOT.git"
	pousse
}
identifiants() {
	kubectl -n argocd create secret generic depot-boutique-helmfile \
		--from-literal=type=git --from-literal=url="$GITEA/$DEPOT.git" \
		--from-literal=username=labadmin --from-literal=password="$GITEA_MDP" \
		--dry-run=client -o yaml |
		kubectl label --local -f - argocd.argoproj.io/secret-type=repository -o yaml |
		kubectl apply -f - >/dev/null
}
nettoie_cluster() {
	local a
	for a in $(kubectl -n argocd get applications -l livre=v6 -o name 2>/dev/null); do
		kubectl -n argocd delete "$a" --wait=true --timeout=180s >/dev/null 2>&1
	done
	for ns in boutique-recette boutique-production; do
		kubectl delete namespace "$ns" --ignore-not-found --wait=true --timeout=180s >/dev/null 2>&1
	done
	kubectl -n argocd delete secret depot-boutique-helmfile --ignore-not-found >/dev/null 2>&1
	gitea DELETE "/repos/$DEPOT" >/dev/null 2>&1
	return 0
}
nettoie() { set +e; nettoie_cluster; rm -rf "$tmp"; }
