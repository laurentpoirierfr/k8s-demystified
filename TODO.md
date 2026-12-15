# Suivi du livre K8s Demystified

Kubernetes expliqué aux collègues qui n'en ont jamais fait, en cinq parties.
Ce fichier n'est pas publié (il est hors de `content/`).

Organisation : `content/docs/<partie>/<chapitre>/`, numérotation par partie et
stable (chapitre `II.3`, page `II.3.2`, annexes `A`, `B`…). Un chapitre =
un `_index.md` + trois pages, du problème vers la solution ; la dernière se
termine par « Ce qu'il faut retenir du chapitre ». Format fixe de chaque
chapitre : le concept, un schéma (SVG clair et sombre), un exercice pratique
reproductible sur un cluster local, puis « ce qu'il faut retenir ».

Une branche `feature/<chapitre>` par chapitre depuis `develop` ; cocher au
moment de la fusion dans `develop` ; une version mineure par chapitre publié.

## Fil rouge et principes

- **Application** : l'API de la boutique en ligne (Go) et sa base PostgreSQL,
  déployées dès la partie II et enrichies à chaque chapitre.
- **Analogies** : le cluster est un port, les nodes des navires, les pods des
  conteneurs, le control plane la capitainerie ; le modèle déclaratif est un
  thermostat.
- **Contexte maison** : les parties IV et V s'appuient sur la stack réellement
  utilisée dans l'entreprise :
  - **CI** : GitHub Actions (construction, tests, image, publication) ;
  - **applications modèles** : Go (l'API de la boutique et les programmes des
    exercices, dans `exemples/`) ;
  - **déploiement** : Argo CD, en GitOps (chapitre V.3) ; Flux seulement cité
    comme alternative.
  - Cloud : EKS, AKS et GKE décrits sans cluster de cloud (chapitre V.4).
- **Captures d'écran** : vues k9s pour rendre le cluster vivant (pods qui
  redémarrent, répliques qui montent, journaux). k9s est installé ; reste à
  choisir l'outil de capture (vhs ou freeze de Charm, pour un rendu SVG ou PNG
  reproductible, en clair et en sombre) et à l'essayer sur le chapitre II.3.
- **Labos** (annexe C) : le **labo léger** `make labo` (minikube, profil
  `k8s-demystified`, 3 nœuds) pour les parties I et II ; le **labo complet**
  `make labo-complet` (k8s-provisioner v2.6.0 : 4 VM Vagrant/VirtualBox,
  kubeadm, Calico, MetalLB, NFS, Istio, Vault, cert-manager, Prometheus,
  Grafana, Loki, Tempo, Keycloak, Gitea, Argo CD) pour les parties III à V.
  Versions dans `versions.env`.
- **Matière première** : les anciennes notes du dépôt sont dans `archives/`
  (principes, Compose ou pod, volumes, ressources, travaux pratiques, Helm,
  chart `my-chart-demo`, `helmfile.yaml`, Nexus). À reprendre dans les
  chapitres concernés, puis supprimer `archives/` quand tout est repris.

## En cours


## À faire

### Socle

- [x] Squelette Hugo + Hugo Book, couverture, licence, PDF, workflow GitHub Pages
- [x] Application fil rouge : API de la boutique en Go + PostgreSQL (`exemples/boutique/`),
      sondes, métriques, arrêt propre ; testée sur PostgreSQL 18 et dans le labo
- [x] CI GitHub Actions de la boutique : tests, image multi-architecture,
      publication sur GHCR au tag `boutique-vX.Y.Z` (`.github/workflows/boutique.yml`)
- [x] Publier la première image : `ghcr.io/laurentpoirierfr/boutique:0.1.0` (amd64, arm64, publique)
- [x] Labo de référence : minikube 3 nœuds (`labo/labo.sh`, `make labo`), annexe C
      présentera aussi kind et k3d
- [x] Versions figées (`versions.env`) : Kubernetes v1.37.0, minikube v1.39.0,
      Helm v4.3.1, Helmfile 1.8.3, Go 1.27.4, PostgreSQL 18 ; Kustomize = `kubectl kustomize`
- [x] Makefile du livre (`make help`)
- [x] Labo complet : `labo/labo-complet.sh`, `make labo-complet` (k8s-provisioner v2.6.0, cloné, jamais recopié)
- [x] Installer VirtualBox 7+ et Vagrant 2.4+ sur le poste, monter le labo complet et
      vérifier l'annexe C.2 (commandes, durée, mémoire) : fait le 5 décembre 2026, v0.9.1
- [x] Captures k9s : `tools/k9s-capture.sh` (k9s dans `script`, rendu SVG par `tools/capture-terminal.py`, sans dépendance)
- [x] Ingress (III.3) : contrôleur Traefik retenu (ingress-nginx retiré en mars 2026, à confirmer
      avant d'écrire le chapitre) ; puis la Gateway API
- [x] Activer GitHub Pages (source : GitHub Actions) et publier la v0.1.0


### Partie I — Comprendre le pourquoi (`content/docs/pourquoi/`)


### Partie II — Les fondations (`content/docs/fondations/`)


### Partie III — Faire tourner une vraie application (`content/docs/application/`)

### Partie IV — Exploiter au quotidien (`content/docs/exploitation/`)

### Partie V — Industrialiser (`content/docs/industrialisation/`)

- [x] **V.8 Écrire un opérateur** (`industrialisation/operateur/`, labo complet, v0.37.0)
  - [x] Code : `exemples/operateur` (controller-runtime 0.25, controller-gen), CRD `Boutique` (copies, base,
        reglages), ConfigMap + Deployment + Service, empreinte des réglages, statut et conditions, finaliseur,
        élection du chef ; test avec le client simulé (second passage sans écriture)
  - [x] Image `ghcr.io/laurentpoirierfr/boutique-operateur:0.1.0` (tag `operateur-v0.1.0`, workflow `operateur.yml`)
  - [x] V.8.1 la CRD seule ; V.8.2 la réconciliation (dérive 78 ms, 109 ms) ; V.8.3 propriétaires, droits,
        chef (16 à 18 s), finaliseur ; renvoi à Go Demystified V.16 ; glossaire (CRD, contrôleur, finaliseur)
  - [ ] Plus tard : `LeaderElectionReleaseOnCancel` (relève en 1 à 2 s) ; un webhook de validation

- [x] **C Monter un labo local** (`annexes/labo-local/`, v0.8.0)
  - [x] C.1 Le labo léger : minikube (`demo.sh`, capture k9s)
  - [x] C.2 Le labo complet : k8s-provisioner (monté et vérifié, v0.9.1 : 34 min, 19 Go, 77 pods)
  - [x] C.2 : un tableau des interfaces web du labo complet (Grafana, Argo CD, Keycloak, Gitea,
        Kiali, Vault…) avec leur URL, leur identifiant et où trouver le mot de passe ; vérifier
        chaque URL dans le navigateur une fois l'étape `sudo` faite (DNS `lab.internal`, autorités
        de certification) ; ajouter aussi le tableau au README et une cible `make labo-complet-urls` ; fait en v0.10.1 (`make labo-complet-urls`, `make labo-complet-mdp N=…`)
  - [x] C.3 Choisir son labo : minikube, kind, k3d, k8s-provisioner, cloud ; quel labo pour quelle partie
  - [x] Relecture, puis fusion dans `develop`
## Fait

- [x] **E Kubernetes, une API avant tout : rusternetes** (`annexes/rusternetes/`, v0.33.0, VM dédiée + labo complet)
  - [x] VM dédiée (`labo/rusternetes/`, `make labo-rusternetes`) : Debian 13, Docker, Rust 1.100.1, Node ; commit a9e82f1 ;
        de zéro en 29 min 47 s ; réseau Docker rusternetes-network ajouté (non créé par le binaire sans CNI)
  - [x] E.1 La même API : v1.37.2, 1 nœud, 71 types ; la boutique du III.5 telle quelle, prête en 27 s, 20 × 200 ;
        ReplicaSet, set env, rollout undo (révisions 2 3) (`demo.sh`, schéma `contrat.svg`)
  - [x] E.2 La console : huit captures (Chrome sans interface, `labo/rusternetes/captures.sh` ; Firefox capture trop tôt),
        thème sombre seulement (`demo.sh`, schéma `vm.svg`)
  - [x] E.3 Ce qui diffère : colonnes NAME et AGE (sauf pods), --skip-auth (can-i : yes, Secrets lisibles sans identité,
        jetons pourtant signés ES256), NetworkPolicy appliquée, readiness oui mais liveness ne relance pas (5 min),
        conteneurs nommés sans l'espace de noms (pod recréé arrêté) (`demo.sh`)
  - [ ] Plus tard : signaler au projet les deux écarts (liveness, noms de conteneurs) ; conformité non vérifiée
        (Hydrophone, 1 h 38, cluster de deux nœuds avec etcd)
  - [x] Relecture, puis fusion dans `develop`
- [x] **D Les pièges classiques et les idées reçues** (`annexes/pieges/`, v0.32.0, labo complet)
  - [x] D.1 Configuration et images : Secret base64, variable figée (fichier suivi en 0 à 2 s), yes et 1.10, busybox = latest et Always (`demo.sh`)
  - [x] D.2 Ressources et sondes : BestEffort, Pending (Insufficient cpu), OOMKilled 137, liveness sans startup → CrashLoopBackOff (`demo.sh`)
  - [x] D.3 Réseau et cycle de vie : sélecteur fautif (Connection refused), targetPort, pod seul non recréé, PID 1 sans trap : 32 s contre 1 s (`demo.sh`)
  - [ ] Plus tard : ndots:5 et les noms externes, limit de processeur et étranglement, suppression d'un espace de noms, horloge des VM
  - [x] Relecture, puis fusion dans `develop`
- [x] **B Aide-mémoire kubectl** (`annexes/aide-memoire-kubectl/`, v0.31.0, labo complet)
  - [x] B.1 Lire, B.2 Agir, B.3 Entrer, joindre, dépanner : un tableau « Pour… / Commande » par page
  - [x] Chaque page : les commandes lancées sur la boutique du III.5 (`demo.sh`), sorties citées
  - [x] Relecture, puis fusion dans `develop`
- [x] **A Glossaire** (`annexes/glossaire/`, v0.30.0, labo complet)
  - [x] A.1 Le cluster et ses objets (parties I et II), A.2 Faire tourner l'application (III et IV), A.3 Industrialiser (V) : une phrase par terme, lien vers le chapitre
  - [x] Chaque page : ses objets lus dans le labo par `objets.sh` (kubectl api-resources : nom court, API, espace de noms) ; 268 types dont 195 par des CRD
  - [ ] Plus tard : compléter à chaque nouveau chapitre
  - [x] Relecture, puis fusion dans `develop`
- [x] **V.4 Cloud managé ou on-premise ?** (`industrialisation/cloud/`, v0.29.0, labo complet, aucun cloud lancé)
  - [x] Les trois clouds, décidé le 2026-12-15 : EKS, AKS, GKE, décrits sans rien lancer (choix de l'auteur)
  - [x] V.4.1 Ce que l'on délègue : plan de contrôle (4 pods statiques, etcd 597 Mo), 11 certificats d'un an, kubeadm upgrade plan 1.37.3 → 1.37.4, modules du labo (`demo.sh`)
  - [x] V.4.2 La boutique sur EKS, AKS et GKE : eks.yaml, aks.yaml, gke.yaml acceptés par l'API ; volumes en attente du pilote CSI, Ingress sans adresse, MetalLB ignore les annotations, rien d'injecté pour l'identité (`demo.sh`)
  - [x] V.4.3 Managé ou on-premise : inventaire du labo (28 % plan de contrôle, 12 % modules du cloud, 60 % à vous), tarifs des plans de contrôle (décembre 2026), cas d'usage (`demo.sh`)
  - [x] Schéma `cloud.svg` (clair et sombre)
  - [ ] Plus tard : un vrai cluster par cloud, créé puis détruit dans le même script, si l'auteur fournit les comptes ; Terraform ou OpenTofu
  - [x] Relecture, puis fusion dans `develop`
- [x] **V.7 Flux CD, l'autre GitOps** (`industrialisation/flux/`, labo complet, Flux v2.10.2 par `flux.sh`, sans CLI)
  - [x] V.7.1 Des contrôleurs et des ressources : 7 contrôleurs, GitRepository et Kustomization (prête en 22 à 43 s), commit appliqué en 25 à 44 s sans rien faire, 2 à 3 s prévenu, dérive défaite en 58 à 62 s (`demo.sh`, `commun.sh`)
  - [x] V.7.2 HelmRelease : boutique (chart du dépôt) et vitrine (OCIRepository), dependsOn, helm list et historique, image inexistante défaite par Rollback to 2 (`demo.sh`) ; chart V.1 corrigé (`+` interdit dans l'étiquette helm.sh/chart)
  - [x] V.7.3 Argo CD ou Flux : suspend et reprise (2 s), Argo CD 912 Mi et Flux 226 Mi, tableau et cas d'usage (`demo.sh`)
  - [x] Schéma `flux.svg` (clair et sombre)
  - [ ] Plus tard : bootstrap de Flux vers Gitea (Flux écrit ses manifestes dans le dépôt) ; webhook Gitea vers le notification-controller ; automatisation des images
  - [x] Relecture, puis fusion dans `develop`
- [x] **V.6 Helmfile dans Argo CD** (`industrialisation/argocd-helmfile/`, labo complet, plugin de l'annexe F)
  - [x] V.6.1 Un plugin pour lire un helmfile : conteneur annexe, dépôt Gitea (helmfile V.2, chart V.1), Application de type Plugin synchronisée en 36 à 135 s, helm list vide (`demo.sh`, `commun.sh`)
  - [x] V.6.2 Un dépôt, deux environnements : recette et production par une variable du plugin, commit sur la recette seule, dérive défaite en 1 s par selfHeal (`demo.sh`)
  - [x] V.6.3 Ce que l'on perd : needs perdu (créées à la même seconde), helmfile cassé (ComparisonError, rien appliqué), git revert ; tableau plugin, Application Helm, Flux (`demo.sh`)
  - [x] Schéma `plugin.svg` (clair et sombre)
  - [ ] Plus tard : vagues de synchronisation par strategicMergePatches ; ApplicationSet par environnement
  - [x] Relecture, puis fusion dans `develop`
- [x] **F Installer le plugin Helmfile d'Argo CD** (`annexes/argocd-helmfile/`, labo complet)
  - [x] Plugin écrit pour le livre sur l'image officielle ghcr.io/helmfile/helmfile:v1.8.3, figée par empreinte (`versions.env`) ; plugins tout faits écartés (lovely, lucj, chatwork, code-tool) : code tiers à relire
  - [x] F.1 Installer : ConfigMap `plugin.yaml`, patch du repo-server (utilisateur 999, /tmp à soi), `labo/argocd-helmfile.sh`, `make labo-complet-plugin-helmfile` (`demo.sh`)
  - [x] F.2 Vérifier, dépanner, retirer : mauvais nom de plugin, journal du conteneur, plugin retiré sous une Application (rien supprimé), rétabli en 4 à 6 s (`demo.sh`)
  - [ ] Plus tard : le patch est effacé par une réinstallation d'Argo CD ; le proposer à k8s-provisioner (valeurs repoServer.extraContainers)
  - [x] Relecture, puis fusion dans `develop`
- [x] **V.5 Secrets externes avec External Secrets Operator** (`industrialisation/external-secrets/`, labo complet, ESO 2.15.0 par `eso.sh`)
  - [x] V.5.1 Le secret hors de git : mot de passe en clair dans 14 fichiers, Vault (KV v2, rôle et politique boutique), SecretStore et ExternalSecret, Secret créé en 1 s, boutique prête sans Secret dans ses manifestes (`demo.sh`, `vault.sh`)
  - [x] V.5.2 La rotation : Secret suivi en 9 s, pods en place inchangés, nouvelle copie refusée par PostgreSQL, ALTER USER puis redémarrage (`demo.sh`)
  - [x] V.5.3 Qui lit quoi, et quel outil : autre espace de noms refusé (`namespace not authorized`), ESO et Vault Secrets Operator côte à côte ; cas d'usage ESO, VSO, injecteur, CSI, Sealed Secrets et SOPS (`demo.sh`)
  - [x] Schéma `coffre.svg` (clair et sombre)
  - [x] V.5.4 Des identifiants à durée de vie (v0.38.0) : moteur database de Vault (NodePort vers PostgreSQL),
        rôle `boutique_app`, rotate-root, `VaultDynamicSecret` d'ESO + Reloader (1 069 × 200 sur 4 min), révocation
        (34 à 36 s d'erreurs) ; piège PGDATABASE ; `nettoie_tout` de vault.sh retire `set -e` (contourné)
  - [ ] Plus tard : retirer les mots de passe en clair des chapitres précédents (ils restent pour que chaque chapitre se lise seul) ; Reloader (fait : annexe G)
  - [x] Relecture, puis fusion dans `develop`
- [x] **V.3 CI/CD et GitOps** (`industrialisation/gitops/`, v0.25.0, labo complet)
  - [x] V.3.1 De git à l'image : exécutions réelles du workflow boutique, étapes de la 0.4.0 (tests 34 s, images 272 s), liste de manifestes amd64/arm64, latest (`demo.sh`)
  - [x] V.3.2 Argo CD : dépôt privé dans le Gitea du labo (VM storage), Application, synchronisation 35 s, commit suivi en 6 s (refresh, comme un webhook), 183 à 413 s sans (`demo.sh`, `commun.sh`)
  - [x] V.3.3 Dérive : OutOfSync sans selfHeal, corrigée en 1 à 3 s avec ; image cassée et git revert ; prune de la vitrine (`demo.sh`)
  - [x] Schémas `chaine.svg`, `boucle.svg` (clair et sombre)
  - [ ] Plus tard : Gitea Actions (l'exécuteur act-runner tourne déjà dans l'espace de noms cicd du labo) pour une CI entièrement locale ; webhook Gitea vers Argo CD ; ApplicationSet par environnement ; Argo CD Image Updater
  - [x] Relecture, puis fusion dans `develop`
- [x] **V.2 Helmfile** (`industrialisation/helmfile/`, v0.24.0, labo complet)
  - [x] V.2.1 Un environnement en un fichier : boutique (chart V.1) et vitrine (podinfo 7.0.0, OCI), needs, apply puis apply sans effet (`demo.sh`)
  - [x] V.2.2 Voir avant de changer : diff et code de sortie 2 ; dérive à la main invisible au diff, vue en --three-way-merge, non corrigée par apply (`demo.sh`)
  - [x] V.2.3 Plusieurs environnements : recette et production, destroy dans l'ordre inverse, espace de noms laissé vide (`demo.sh`)
  - [x] Schémas `helmfile.svg`, `derive.svg` (clair et sombre)
  - [x] Archives : `archives/helm/helmfile/helmfile.yaml` repris (dépôt Nexus local non repris)
  - [x] Relecture, puis fusion dans `develop`
- [x] **V.1 Helm et Kustomize** (`industrialisation/helm-kustomize/`, v0.23.0, labo complet)
  - [x] V.1.1 Kustomize : base, déclinaisons recette et production, configMapGenerator (le pod repart, l'ancienne ConfigMap reste) (`demo.sh`)
  - [x] V.1.2 Helm : chart de la boutique (`helm/boutique`), checksum/config, install, upgrade, rollback (révision 3), Secrets sh.helm.release (`demo.sh`)
  - [x] V.1.3 version et appVersion : tag forcé, helm list ment (0.4.0 annoncé, 0.3.0 en service) ; helm package --app-version ; la charte Traefik 43.1.0 / v3.8.0 ; Helm ou Kustomize (`demo.sh`)
  - [x] Schémas `kustomize.svg`, `helm.svg` (clair et sombre)
  - [x] Archives : notes Helm reprises (chart, release, dépôt, upgrade, rollback) ; le dépôt stable et mysql des archives ne sont pas repris
  - [x] Relecture, puis fusion dans `develop`
- [x] **G Redémarrer quand la configuration change : Reloader** (`annexes/reloader/`, v0.35.0, labo complet)
  - [x] Installation : charte Helm stakater/reloader 2.2.21 (Reloader v1.4.25, `RELOADER_CHART_VERSION`),
        `reloader.sh`, `reloader-valeurs.yaml`
  - [x] G.1 Installer, s'abonner : sans Reloader rien ne bouge (60 s) ; annotation auto, révision en 2 s, à jour en 5 s,
        variable STAKATER_…_CONFIGMAP, journal (`demo.sh`, schéma `cycle.svg`)
  - [x] G.2 Choisir ce qui redémarre : auto ignore un ConfigMap non utilisé, reload par nom ; 324 × 200 pendant un
        redémarrage ; PGHOST faux : copie jamais prête, 339 × 200, retour à la bonne valeur = ancien ReplicaSet (révision 4) (`demo.sh`)
  - [x] G.3 Un secret tourné : Vault → ESO → Reloader en 2 s ; copie refusée par PostgreSQL ; ALTER USER, fini en 16 s ;
        1 247 requêtes en 200 ; tableau des autres façons (fichier, Kustomize, Helm checksum, VSO) (`demo.sh`)
  - [x] Relecture, puis fusion dans `develop`
- [x] **IV.6 Les traces : OpenTelemetry et Tempo** (`exploitation/traces/`, v0.34.0, labo complet)
  - [x] Boutique 0.5.0 : SDK OpenTelemetry (`telemetrie.go`, variables `OTEL_*`), otelhttp (sans sondes ni /metrics),
        otelpgx, trace_id dans le journal ; image publiée au tag `boutique-v0.5.0`
  - [x] IV.6.1 Une requête de bout en bout : set image + set env, commande, du trace_id du journal à l'arbre dans Tempo
        (`demo.sh`, `traces.py`, schéma `chemin.svg`)
  - [x] IV.6.2 Trouver la requête lente : TraceQL (durée, code, structure `>>`), commande bloquée par LOCK TABLE
        (le temps dans l'UPDATE), calcul (un span seul : le temps dans le code) (`demo.sh`)
  - [x] IV.6.3 Échantillonner, propager : 200 → 200 traces, 10 % → ~20, journal 200 trace_id ; traceparent 01/00
        suivi (10/0), racine absente (`demo.sh`)
  - [x] Lien Loki → Tempo dans Grafana : champ dérivé `"trace_id":"(\w+)"` (`grafana.sh`), captures connectées
        par Chrome sans interface et CDP (`capture.py`, sans bibliothèque tierce) ; Grafana OOMKilled à 512 Mi → 1 Gi
  - [x] Tail sampling dans le collecteur (`tail-sampling.yaml`, IV.6.3 section 4) : erreurs et lenteurs toutes gardées,
        ~10 % du reste ; configuration d'origine remise
  - [ ] Plus tard : métriques exemplaires (exemplars), deux étages de collecteurs (loadbalancing)
  - [x] Labo : les horloges des VM retardaient d'environ 2 min (VBoxService ne remet l'heure qu'au-delà de 20 min
        d'écart) : seuil à 1 s, `labo/labo-complet.sh horloges` (`make labo-complet-horloges`, appelé par `demarre`),
        Vagrantfile de rusternetes ; annexe C.2 (v0.36.0)
  - [x] Relecture, puis fusion dans `develop`
- [x] **IV.5 Service mesh avec Istio** (`exploitation/istio/`, v0.22.0, labo complet)
  - [x] IV.5.1 Le sidecar et le mTLS : 2/2, istio-init, identité SPIFFE (sa/caisse), PERMISSIVE puis STRICT (témoin rejeté) (`demo.sh`)
  - [x] IV.5.2 Le routage : canari 90/10 (175/25), copie bloquée 9/30 perdues, délai et nouvelles tentatives 30/30 en 0,34 s ; ROUND_ROBIN pour la démonstration (`demo.sh`)
  - [x] IV.5.3 Coût : +2 ms de médiane par saut, 4 proxys = 185 Mi contre 48 Mi d'applications ; compteurs lus par pilot-agent ; mode ambiant présenté (`demo.sh`, `compte.py`)
  - [x] Schémas `sidecar.svg`, `routage.svg` (clair et sombre)
  - [ ] Labo : Prometheus, dans le maillage, lit les statistiques de son propre proxy sur chaque cible istio-proxies (port 15090) ; à corriger dans le labo (excludeOutboundPorts 15090). Vérifier si c'est aussi la cause du retard des métriques cAdvisor (IV.3.2)
  - [ ] Plus tard : AuthorizationPolicy, miroir, mode ambiant dans un labo
  - [x] Relecture, puis fusion dans `develop`
- [x] **IV.4 Namespaces, RBAC et sécurité** (`exploitation/securite/`, v0.21.0, labo complet)
  - [x] IV.4.1 Un espace de noms par équipe : ResourceQuota, LimitRange (défauts, max), 4 copies sur 8, réseau non isolé (`demo.sh`)
  - [x] IV.4.2 RBAC : Role, RoleBinding, auth can-i, jeton de l'équipe (refus détaillés), jeton default d'un pod (403) (`demo.sh`)
  - [x] IV.4.3 Durcir : Pod Security restricted, utilisateur numérique 65532 (distroless), PostgreSQL en 70, NetworkPolicy « tout refuser puis ouvrir » (`demo.sh`)
  - [x] Schémas `rbac.svg`, `reseau.svg` (clair et sombre)
  - [ ] Plus tard : identité des humains (OIDC, Keycloak du labo), Kyverno, audit du serveur d'API
  - [x] Relecture, puis fusion dans `develop`
- [x] **IV.3 Logs, métriques et observabilité** (`exploitation/observabilite/`, v0.20.0, labo complet)
  - [x] IV.3.1 Les journaux : Alloy, Loki, LogQL ; 30/6/4 par code ; pod supprimé retrouvé ; événements gardés (`demo.sh`)
  - [x] IV.3.2 Les métriques : ServiceMonitor (Service étiqueté, port nommé http dans ressources/boutique.yaml), débit par code, p95, redémarrages (`demo.sh`)
  - [x] IV.3.3 Alerter : PrometheusRule, PostgreSQL arrêté, pending à 31 s, firing à 88 s, résolue 30 s après le retour ; Alertmanager sans destinataire (`demo.sh`)
  - [x] Schémas `chemins.svg`, `cycle.svg` (clair et sombre)
  - [ ] À comprendre : les métriques de processeur de cAdvisor arrivent en retard (ou pas) pour des pods de moins de quelques minutes ; écartées de IV.3.2
  - [ ] Plus tard : tableaux de bord Grafana, destinataire Alertmanager réel (les traces : chapitre IV.6)
  - [x] Relecture, puis fusion dans `develop`
- [x] **IV.2 Débugger un pod qui ne démarre pas** (`exploitation/debug/`, v0.19.0, labo complet)
  - [x] IV.2.1 Les symptômes : six pods cassés, six STATUS ; le STATUS alterne (Error / CrashLoopBackOff, ErrImagePull / ImagePullBackOff) ; événements (`demo.sh`)
  - [x] IV.2.2 Remonter à la cause : logs (--previous vide), OOMKilled 137, journal du conteneur d'init, CreateContainerError (CRI-O), Running 0/1 et adresses non prêtes (`demo.sh`)
  - [x] IV.2.3 kubectl debug : conteneur éphémère (processus, /proc/1/root, variables), --copy-to, debug node (hostPID, /host, /var/log/pods) (`demo.sh`)
  - [x] Schémas `etapes.svg`, `debug.svg` (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **IV.1 kubectl, les commandes indispensables** (`exploitation/kubectl/`, v0.18.0, labo complet)
  - [x] IV.1.1 Lire : get, -l, --field-selector, custom-columns-file, --sort-by, jsonpath, describe, events, explain ; piège du tableau découpé par awk ; <invalid> ago (horloges) (`demo.sh`)
  - [x] IV.1.2 Modifier : scale puis apply (écrasé en silence, diff l'annonce) ; apply --server-side, conflit, managedFields, --force-conflicts ; patch stratégique ou merge ; rollout undo (`demo.sh`)
  - [x] IV.1.3 Suivre : get -w --output-watch-events (34 événements, 21 s), wait, logs -l --prefix, kubeconfig et contextes sur une copie (`demo.sh`)
  - [x] Schémas `lire.svg`, `proprietaires.svg`, `kubeconfig.svg` (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **III.7 Traefik en détail** (`application/traefik/`, v0.17.0, labo complet)
  - [x] III.7.1 Routes et middlewares : IngressRoute, headers, basicAuth (401), rateLimit (5 × 200, 15 × 429), priorités, API par port-forward (`demo.sh`)
  - [x] III.7.2 L'adresse du client : externalTrafficPolicy Cluster (Traefik voit un nœud, 403) puis Local (le poste, 200) ; annonce MetalLB ; Traefik remis comme au III.3 (`demo.sh`)
  - [x] III.7.3 mTLS : TLSOption clientAuth, certificat client de cert-manager ; certificate required, unknown ca, CN transmis à la vitrine ; comparaison avec Istio (`demo.sh`)
  - [x] Schémas `routes.svg`, `politique.svg`, `mtls.svg` (clair et sombre)
  - [ ] Non traités, pour plus tard : Let's Encrypt (le labo n'a pas de nom public), journaux d'accès, IngressRouteTCP
  - [x] Relecture, puis fusion dans `develop`
- [x] **III.6 Volumes et systèmes de fichiers en détail** (`application/volumes/`, v0.16.0, labo complet)
  - [x] III.6.1 Les fichiers d'un conteneur : overlay, couche d'écriture perdue au redémarrage ; readOnlyRootFilesystem ; PostgreSQL réparé par deux emptyDir (`demo.sh`)
  - [x] III.6.2 Les volumes du pod : emptyDir en mémoire OOMKilled et données gardées ; projected, downward API, jeton ; hostPath et admin.conf (`demo.sh`)
  - [x] III.6.3 Droits et modes d'accès : fsGroup (Secret oui, NFS non) ; RWO non imposé sur NFS ; RWOP Pending (`demo.sh`)
  - [x] Schémas `couches.svg`, `volumes.svg`, `modes.svg` (clair et sombre)
  - [ ] Non traités, pour plus tard : volumes éphémères génériques, `volumeMode: Block`, extension de volume, instantanés CSI (le labo n'a pas de pilote CSI)
  - [x] Relecture, puis fusion dans `develop`
- [x] **III.5 Requests, limits et autoscaling** (`application/ressources/`, v0.15.0, labo complet)
  - [x] Boutique 0.4.0 : `GET /calcul` et `POST /memoire` (`PANNES_SIMULEES=oui`), image publiée
  - [x] III.5.1 Réserver : allocatable et requests des nœuds, pod Pending (Insufficient cpu), 20 copies de 500m : 5 placées (`demo.sh`)
  - [x] III.5.2 Plafonner : calcul ×10 sous 100m, OOMKilled (137) à 128 Mi, classes de QoS ; PostgreSQL BestEffort (`demo.sh`)
  - [x] III.5.3 L'HPA : 2 → 10 copies sous la charge, retour à 2 après la fenêtre de stabilisation (`demo.sh`)
  - [x] Schémas `requests.svg`, `limites.svg`, `hpa.svg` (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **III.4 Health checks : liveness, readiness, startup** (`application/sondes/`, v0.14.0, labo complet)
  - [x] Boutique 0.3.0 : panne simulée `POST /panne` (`PANNES_SIMULEES=oui`), image publiée
  - [x] III.4.1 Vivant ou bloqué : sans liveness, Running indéfiniment ; avec, redémarrée à +21 s (`demo.sh`)
  - [x] III.4.2 Un démarrage lent : liveness seule, CrashLoopBackOff ; startup, prêtes à 66 s (`demo.sh`)
  - [x] III.4.3 La mauvaise sonde : base arrêtée 150 s ; liveness /readyz sans startup, retour en 98 s au lieu de 5 (`demo.sh`)
  - [x] Schémas `sondes.svg`, `demarrage.svg`, `piege.svg` (clair et sombre)
  - [x] Labo complet : controlplane passé de 6 à 10 Go (saturé, contrôleurs en boucle) ; `make labo-complet-redimensionne`, annexe C.2
  - [x] Relecture, puis fusion dans `develop`
- [x] **III.3 Ingress et exposition vers l'extérieur** (`application/ingress/`, v0.13.0, labo complet)
  - [x] Contrôleur Traefik confirmé : ingress-nginx archivé en mars 2026 ; Traefik 3.8 (charte 43.1.0), Gateway API v1.7.0 (`versions.env`, `traefik.sh`)
  - [x] III.3.1 Une adresse pour plusieurs applications : LoadBalancer, Ingress par nom et chemin, X-Forwarded-For = un nœud (`demo.sh`)
  - [x] III.3.2 HTTPS : cert-manager en 0 à 3 s, 90 jours, J-30 ; autorité, SNI, horloge ; redirection par middleware (`demo.sh`)
  - [x] III.3.3 La Gateway API : trois rôles, route refusée (NotAllowedByListeners), canari 180/20 (`demo.sh`)
  - [x] Schémas `controleur.svg`, `https.svg`, `gateway.svg` (clair et sombre)
  - [x] Annexe C.2 : les réglages resolvectl se perdent au redémarrage du poste
  - [x] Relecture, puis fusion dans `develop`
- [x] **III.2 Le stockage : volumes, PV et PVC** (`application/stockage/`, v0.12.0, labo complet)
  - [x] III.2.1 Des données qui survivent au pod : sans volume, base vide dès le redémarrage du conteneur ; emptyDir ; PVC NFS (`demo.sh`)
  - [x] III.2.2 La réclamation, le volume et la classe : provisionnement dynamique, 300 Mo dans 100 Mi, Delete (archive) et Retain (`demo.sh`)
  - [x] III.2.3 Le StatefulSet : noms et réclamations stables, création ordonnée, 3 copies = 3 bases, sauvegarde CronJob (`demo.sh`)
  - [x] Promesses tenues : StatefulSet et Service sans tête (II.5.2), Job et CronJob (II.3)
  - [x] Schémas `volume.svg`, `pvc.svg`, `statefulset.svg` (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **III.1 ConfigMaps et Secrets** (`application/configuration/`, v0.11.0, labo complet)
  - [x] III.1.1 La configuration hors de l'image : fichier monté à jour en 76-84 s, variable et subPath jamais (`demo.sh`)
  - [x] III.1.2 Ce que protège un Secret : base64, create pods suffit pour le lire, etcd en clair (léger) ou chiffré KMS Vault (complet) (`demo.sh`)
  - [x] III.1.3 Changer la configuration sans surprise : ConfigMap immuable, nom à empreinte Kustomize, mise à jour en 6 s (`demo.sh`)
  - [x] Schémas `configmap.svg`, `secret.svg`, `changement.svg` (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **II.5 Services et réseau** (`fondations/services/`, v0.10.0)
  - [x] II.5.1 Le Service, une adresse stable : liste (EndpointSlice) en 0,6 s, quarantaine, pods non prêts, limite ICMP (`demo.sh`)
  - [x] II.5.2 Le DNS du cluster : noms d'un espace de noms à l'autre, Service sans tête, 12 requêtes pour un nom externe (`demo.sh`)
  - [x] II.5.3 De l'adresse du Service au pod : règles iptables, liste en 60-80 ms puis règles +20-50 ms, NodePort, LoadBalancer en attente (`demo.sh`)
  - [x] Schémas `service.svg`, `dns.svg`, `kube-proxy.svg` (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **II.4 Deployments et ReplicaSets** (`fondations/deployments/`, v0.9.0)
  - [x] Image `boutique:0.2.0` publiée (tag `boutique-v0.2.0`)
  - [x] II.4.1 Deployment, ReplicaSet, pods (`demo.sh`)
  - [x] II.4.2 Mise à jour progressive sous trafic : A 2-3 erreurs, B (sonde seule) 2-5, C (sonde et 5 s) 0 sur 4 passages (`demo.sh`) ; corrigé en v0.9.1 (l'ancien essai B gardait `DELAI_ARRET=0`)
  - [x] II.4.3 Retour arrière : historique, image inexistante, `rollout undo` (`demo.sh`)
  - [x] Schémas : chaîne, mise à jour et course à l'arrêt, blocage (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **II.3 Le Pod, la brique de base** (`fondations/pod/`, v0.7.0)
  - [x] II.3.1 Anatomie : trois conteneurs, réseau et volume partagés, `pause` (`demo.sh`, capture k9s)
  - [x] II.3.2 La vie d'un pod : init, phases, délai de redémarrage, politiques (`demo.sh`)
  - [x] II.3.3 Pourquoi pas à la main : pod figé, pod nu perdu, contrôleurs (`demo.sh`)
  - [x] Schémas : pod, cycle de vie, contrôleurs (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **II.2 Le modèle déclaratif** (`fondations/declaratif/`, v0.6.0)
  - [x] Manifeste de la boutique : `manifeste/boutique.yaml` (espace de noms, 2 Deployments, 2 Services)
  - [x] II.2.1 Impératif ou déclaratif : le thermostat, `create` ou `apply` (`demo.sh`)
  - [x] II.2.2 Anatomie d'un manifeste : spec, status, generation, étiquettes (`demo.sh`)
  - [x] II.2.3 Kubernetes corrige l'écart : `diff`, dérive, deux boucles (`demo.sh`)
  - [x] Schémas : thermostat, anatomie, deux boucles (clair et sombre)
  - [x] Correctif II.1 : `minikube ssh` renvoyait des `\r` dans les résultats
  - [x] Relecture, puis fusion dans `develop`
- [x] **II.1 L'architecture d'un cluster** (`fondations/architecture/`, v0.5.0)
  - [x] II.1.1 Le control plane : composants, pods statiques, API REST, etcd (`demo.sh`)
  - [x] II.1.2 Les nœuds : kubelet, containerd, kube-proxy, CNI, bail (`demo.sh`)
  - [x] II.1.3 Le parcours d'un pod ; sans planificateur, kubelet ou serveur d'API (`demo.sh`)
  - [x] Schémas : architecture, anatomie d'un nœud, séquence (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **I.3 L'orchestration** (`pourquoi/orchestration/`, v0.4.0)
  - [x] I.3.1 Ce qu'une machine ne sait pas faire : `--restart`, trois copies sans adresse (`demo.sh`)
  - [x] I.3.2 Ce que fait un orchestrateur : boucle de réconciliation, six gestes dans le labo (`demo.sh`)
  - [x] I.3.3 Kubernetes, et quand s'en passer : origine, apports, coût, alternatives
  - [x] Schémas : sans orchestrateur, boucle de réconciliation, choisir (clair et sombre)
  - [x] Labo : le control plane ne reçoit plus les pods des applications (taint)
  - [x] Relecture, puis fusion dans `develop`
- [x] **I.2 Docker en 20 minutes** (`pourquoi/docker/`, v0.3.0)
  - [x] I.2.1 L'image : Dockerfile, couches, cache, étapes multiples (`demo.sh`)
  - [x] I.2.2 Le conteneur : réseau, journaux, exec, états, stop ou kill (`demo.sh`)
  - [x] I.2.3 Le registre : nom d'image, tag ou empreinte, index multi-architecture, GHCR (`demo.sh`)
  - [x] Schémas : couches, cycle de vie, nom d'image (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] **I.1 Des serveurs aux conteneurs** (`pourquoi/serveurs-conteneurs/`, v0.2.0)
  - [x] I.1.1 Une application, un serveur : serveur partagé, « ça marche sur mon poste », flocon de neige
  - [x] I.1.2 Machines virtuelles et conteneurs : namespaces, cgroups, image ; démonstration (`demo.sh`)
  - [x] I.1.3 Ce que les conteneurs ne règlent pas : conteneur standard, besoins d'orchestration, l'image du port
  - [x] Schémas : serveur partagé, empilements, port (clair et sombre)
  - [x] Relecture, puis fusion dans `develop`
- [x] Plan du livre (5 parties, 21 chapitres, 4 annexes), Helmfile ajouté en V.2
