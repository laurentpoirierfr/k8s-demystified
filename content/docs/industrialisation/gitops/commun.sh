# Fonctions communes aux démonstrations V.3.2 et V.3.3 (à charger par «. »).
# Gitea : le dépôt labadmin/boutique-deploiement ; Argo CD : l'Application
# boutique-recette. Le mot de passe de Gitea est lu dans Vault, jamais écrit.

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
export KUBECONFIG=$KUBECONFIG_LABO
RACINE=$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)
GITEA=https://gitea.lab.internal:3000
DEPOT=labadmin/boutique-deploiement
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
# git sur le poste : l'autorité du labo, le nom résolu, le mot de passe par
# un « askpass » qui le lit dans l'environnement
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
# l'état de l'Application, en une ligne
etat() {
	kubectl -n argocd get application boutique-recette -o jsonpath='{.status.sync.status} {.status.health.status} {.status.sync.revision}' 2>/dev/null |
		awk '{printf "%s, %s, révision %s", $1, $2, substr($3, 1, 7)}'
}
# attend que l'Application soit synchronisée et saine, sur ce commit
attend() {   # attend COMMIT
	until [ "$(kubectl -n argocd get application boutique-recette \
		-o jsonpath='{.status.sync.status}/{.status.health.status}/{.status.sync.revision}' 2>/dev/null)" = "Synced/Healthy/$1" ]; do
		sleep 1
	done
}
rafraichit() {   # ce que ferait un webhook de Gitea : relire le dépôt tout de suite
	kubectl -n argocd annotate application boutique-recette argocd.argoproj.io/refresh=normal --overwrite >/dev/null
}
# un dépôt neuf, avec la base et la recette du chapitre V.1
depot_neuf() {
	gitea DELETE "/repos/$DEPOT" >/dev/null
	gitea POST /user/repos '{"name":"boutique-deploiement","private":true,"default_branch":"main"}' >/dev/null
	mkdir -p "$tmp/depot/overlays"
	cp -r "$RACINE/content/docs/industrialisation/helm-kustomize/kustomize/base" "$tmp/depot/"
	cp -r "$RACINE/content/docs/industrialisation/helm-kustomize/kustomize/overlays/recette" "$tmp/depot/overlays/"
	git -C "$tmp/depot" init -q -b main
	git_ add -A
	git_ commit -q -m "Recette de la boutique : la base et sa déclinaison"
	git_ remote add origin "$GITEA/$DEPOT.git"
	git_ push -q origin main 2>&1 | grep -v '^remote:' || true
}
# les identifiants du dépôt, pour Argo CD : un Secret, hors de git
identifiants() {
	kubectl -n argocd create secret generic depot-boutique \
		--from-literal=type=git --from-literal=url="$GITEA/$DEPOT.git" \
		--from-literal=username=labadmin --from-literal=password="$GITEA_MDP" \
		--dry-run=client -o yaml |
		kubectl label --local -f - argocd.argoproj.io/secret-type=repository -o yaml |
		kubectl apply -f - >/dev/null
}
# le cluster et Gitea, remis à blanc (au début, et à la fin)
nettoie_cluster() {
	kubectl -n argocd delete application boutique-recette --ignore-not-found --wait=true --timeout=180s >/dev/null 2>&1
	kubectl delete namespace "$NS" --ignore-not-found --wait=true --timeout=180s >/dev/null 2>&1
	kubectl -n argocd delete secret depot-boutique --ignore-not-found >/dev/null 2>&1
	gitea DELETE "/repos/$DEPOT" >/dev/null 2>&1
	return 0
}
nettoie() { set +e; nettoie_cluster; rm -rf "$tmp"; }
