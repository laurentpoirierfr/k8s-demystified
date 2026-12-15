# K8s Demystified — raccourcis du livre.
# `make` ou `make help` affiche la liste des cibles.

# --- Le livre (commun à tous les livres du skill livre-technique) ------------
LIVRE      ?= $(notdir $(CURDIR))
SKILL      ?= $(HOME)/.claude/skills/livre-technique
PORT       ?= 1313
# Version d'une release : make release V=0.2.0 T="Chapitre II.3 Le Pod"
V          ?=
T          ?=

# Testcontainers sans Docker : viser le socket de Podman s'il existe
# (systemctl --user enable --now podman.socket).
ifeq ($(origin DOCKER_HOST),undefined)
  ifneq ($(wildcard $(XDG_RUNTIME_DIR)/podman/podman.sock),)
    export DOCKER_HOST := unix://$(XDG_RUNTIME_DIR)/podman/podman.sock
  endif
endif

.DEFAULT_GOAL := help
.PHONY: help serve site verifie pdf schema exemples release nettoie

help: ## Affiche cette aide
	@grep -hE '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-22s\033[0m %s\n", $$1, $$2}'

serve: ## Prévisualise le livre avec rechargement à chaud (http://localhost:1313/<livre>/)
	hugo server --port $(PORT) --renderToMemory

site: ## Construit le site dans public/
	hugo --gc --minify

verifie: ## Vérifie le livre : construction, liens, numérotation, licence, exemples, historique
	$(SKILL)/verifie.sh

pdf: site ## Construit le livre PDF dans public/<livre>.pdf (Docker ou Podman)
	pdf/construit.sh public/$(LIVRE).pdf

schema: ## Capture un schéma SVG en PNG pour le relire : make schema F=chemin/schema.svg
	@test -n "$(F)" || { echo "usage : make schema F=chemin/du/schema.svg"; exit 1; }
	$(SKILL)/capture.sh $(F)
	$(SKILL)/capture.sh --sombre $(F)

exemples: ## Formate, vérifie et teste les programmes Go de exemples/
	@test -f go.work || { echo "pas de go.work : aucun exemple Go"; exit 0; }
	@for m in $$(go work edit -json | python3 -c 'import json,sys; print(" ".join(u["DiskPath"] for u in json.load(sys.stdin).get("Use") or []))'); do \
		echo "== $$m"; \
		test -z "$$(gofmt -l $$m)" || { gofmt -l $$m; exit 1; }; \
		(cd $$m && go vet ./... && go test -count=1 ./...) || exit 1; \
	done

release: verifie ## Publie une version : make release V=0.2.0 T="titre court" (git flow, push)
	@test -n "$(V)" || { echo "usage : make release V=X.Y.Z"; exit 1; }
	git flow release start v$(V)
	GIT_MERGE_AUTOEDIT=no git flow release finish -m "Version $(V)$(if $(T), : $(T))" v$(V)
	git push origin main develop
	git push origin v$(V)
	@echo "→ suivre la publication : gh run watch"

nettoie: ## Supprime les fichiers construits
	rm -rf public resources/_gen .hugo_build.lock

# --- Propre à ce livre : le labo et l'application fil rouge ------------------
.PHONY: labo labo-etat labo-image labo-essai labo-arrete labo-supprime boutique

labo: ## Démarre le cluster du labo (minikube, 3 nœuds, metrics-server)
	labo/labo.sh demarre

labo-etat: ## Nœuds et pods système du labo
	labo/labo.sh etat

labo-image: ## Construit l'image boutique et la charge dans le labo
	labo/labo.sh image

labo-essai: ## Vérifie que le labo fait tourner la boutique et sa base
	labo/labo.sh essai

labo-arrete: ## Arrête le labo (sans le supprimer)
	labo/labo.sh arrete

labo-supprime: ## Supprime le cluster du labo
	labo/labo.sh supprime

boutique: ## Teste l'API boutique (format, vet, tests)
	cd exemples/boutique && test -z "$$(gofmt -l .)" && go vet ./... && go test -count=1 ./...

# --- Labo complet (parties III à V) : k8s-provisioner, Vagrant et VirtualBox ---
.PHONY: labo-complet labo-complet-etat labo-complet-urls labo-complet-mdp labo-complet-arrete labo-complet-supprime labo-complet-redimensionne labo-complet-horloges labo-complet-plugin-helmfile

labo-complet: ## Crée le labo complet (4 VM kubeadm, k8s-provisioner ; annexe C)
	labo/labo-complet.sh demarre

labo-complet-etat: ## Nœuds du labo complet
	labo/labo-complet.sh etat

labo-complet-urls: ## Interfaces web du labo complet : URL, compte, réponse
	labo/labo-complet.sh urls

labo-complet-mdp: ## Un mot de passe du labo complet, lu dans Vault (N=grafana, argocd, sso…)
	@labo/labo-complet.sh mdp $(N)

labo-complet-arrete: ## Arrête les VM du labo complet
	labo/labo-complet.sh arrete

labo-complet-redimensionne: ## Donne à controlplane la mémoire du livre (10 Go ; le redémarre)
	labo/labo-complet.sh redimensionne

labo-complet-horloges: ## Remet les VM du labo complet à l'heure du poste (après une mise en veille)
	labo/labo-complet.sh horloges

labo-complet-plugin-helmfile: ## Installe le plugin Helmfile d'Argo CD dans le labo complet (annexe F)
	labo/argocd-helmfile.sh installe

labo-complet-supprime: ## Supprime les VM du labo complet
	labo/labo-complet.sh supprime

# --- Annexe E : rusternetes, dans sa propre VM ---------------------------------
.PHONY: labo-rusternetes labo-rusternetes-etat labo-rusternetes-journal labo-rusternetes-arrete labo-rusternetes-supprime

labo-rusternetes: ## Crée la VM de rusternetes, le construit et le lance (annexe E)
	labo/rusternetes.sh demarre

labo-rusternetes-etat: ## VM, service et nœuds de rusternetes
	labo/rusternetes.sh etat

labo-rusternetes-journal: ## Dernières lignes du service rusternetes
	labo/rusternetes.sh journal

labo-rusternetes-arrete: ## Arrête la VM de rusternetes
	labo/rusternetes.sh arrete

labo-rusternetes-supprime: ## Supprime la VM de rusternetes
	labo/rusternetes.sh supprime
