#!/usr/bin/env bash
# Chapitre III.1.1 : la configuration hors de l'image, et ce que voit un pod
# quand elle change.
#   make labo-complet && ./demo.sh
#
# 1. Le ConfigMap, vu de l'intérieur d'un conteneur : variables et fichiers.
# 2. On le modifie trois fois : au bout de combien de temps le fichier
#    monté change-t-il ? Et la variable, et le fichier monté par subPath ?
# 3. Un redémarrage des pods, et tout est à jour.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; installe config.yaml et
# boutique.yaml dans l'espace de noms boutique, supprimé à la fin.
# Durée : 3 à 5 minutes.
set -euo pipefail
cd "$(dirname "$0")"

KUBECONFIG_LABO=${KUBECONFIG_LABO:-$HOME/.kube/config-k8s-lab}
NS=boutique
k() { kubectl --kubeconfig "$KUBECONFIG_LABO" "$@"; }
titre() { printf '\n== %s\n' "$1"; }
efface() {
	k delete namespace "$NS" --ignore-not-found --wait=false >/dev/null 2>&1 || true
	until ! k get namespace "$NS" >/dev/null 2>&1; do sleep 1; done
}
# ce que voit la vitrine : variable, fichier monté, fichier monté par subPath
vu() {
	k -n "$NS" exec deploy/vitrine -- sh -c \
		'echo "$DELAI_ARRET|$(cat /config/bandeau.txt)|$(cat /sous-chemin/bandeau.txt)"'
}
affiche() {
	IFS='|' read -r var fic sous <<<"$(vu)"
	printf '  variable DELAI_ARRET          : %s\n' "$var"
	printf '  fichier /config/bandeau.txt   : %s\n' "$fic"
	printf '  fichier monté par subPath     : %s\n' "$sous"
}
trap efface EXIT
efface
k apply -f boutique.yaml -f config.yaml >/dev/null
k -n "$NS" wait --for=condition=Available deployment/postgres deployment/boutique deployment/vitrine --timeout=300s >/dev/null

titre "1. Le ConfigMap, vu d'un conteneur"
k -n "$NS" exec deploy/vitrine -- sh -c 'env | grep -E "^(PG|DELAI)" | sort' | sed 's/^/  /'
echo "  fichiers de /config : $(k -n "$NS" exec deploy/vitrine -- ls /config | tr '\n' ' ' | sed 's/ $//')"
echo "boutique : $(k -n "$NS" get deployment boutique -o jsonpath='{.status.readyReplicas}') copie(s) prête(s), base trouvée par PGHOST"

titre "2. On modifie le ConfigMap"
n=0
for prix in 40 30 20; do
	n=$((n + 1))
	debut=$(date +%s)
	k -n "$NS" patch configmap boutique-config --type=merge \
		-p "{\"data\":{\"DELAI_ARRET\":\"${n}0s\",\"bandeau.txt\":\"Livraison offerte dès $prix €\\n\"}}" >/dev/null
	until vu | cut -d'|' -f2 | grep -q "$prix €"; do
		sleep 1
		[ $(($(date +%s) - debut)) -lt 300 ] || { echo "  pas de changement en 300 s"; break; }
	done
	echo "modification $n (bandeau à $prix €, DELAI_ARRET=${n}0s) : fichier à jour en $(($(date +%s) - debut)) s"
done
echo "après les trois modifications :"
affiche

titre "3. Après un redémarrage des pods"
k -n "$NS" rollout restart deployment/vitrine >/dev/null
k -n "$NS" rollout status deployment/vitrine --timeout=120s >/dev/null
until [ "$(k -n "$NS" get pods -l app=vitrine --no-headers | wc -l)" = 1 ]; do sleep 1; done
affiche
