# Suivi du livre k8s demystified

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
  - Cloud : à préciser pour le chapitre V.4 (EKS, AKS, GKE ou on-premise).
- **Matière première** : les anciennes notes du dépôt sont dans `archives/`
  (principes, Compose ou pod, volumes, ressources, travaux pratiques, Helm,
  chart `my-chart-demo`, `helmfile.yaml`, Nexus). À reprendre dans les
  chapitres concernés, puis supprimer `archives/` quand tout est repris.

## En cours

## À faire

### Socle

- [x] Squelette Hugo + Hugo Book, couverture, licence, PDF, workflow GitHub Pages
- [ ] Application fil rouge : API de la boutique en Go + PostgreSQL, image construite
      et publiée par GitHub Actions (`exemples/boutique/`, voir le skill go-api)
- [ ] Labo de référence : script de création d'un cluster kind pour les exercices
- [ ] Décider des versions figées : Kubernetes, kind, Helm, Helmfile, Kustomize
- [ ] Activer GitHub Pages (source : GitHub Actions) et publier la v0.1.0


### Partie I — Comprendre le pourquoi (`content/docs/pourquoi/`)

- [ ] **I.1 Des serveurs aux conteneurs** (`pourquoi/serveurs-conteneurs/`) : le problème que Kubernetes résout : dépendances, environnements, densité.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **I.2 Docker en 20 minutes** (`pourquoi/docker/`) : images, conteneurs, registres : de quoi construire et lancer l'API de la boutique.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **I.3 L'orchestration** (`pourquoi/orchestration/`) : pourquoi un seul conteneur ne suffit pas : pannes, montée en charge, mises à jour.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`

### Partie II — Les fondations (`content/docs/fondations/`)

- [ ] **II.1 L'architecture d'un cluster** (`fondations/architecture/`) : control plane, nodes, etcd, kubelet : qui fait quoi dans le port.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **II.2 Le modèle déclaratif** (`fondations/declaratif/`) : on décrit l'état voulu, Kubernetes s'occupe d'y arriver, comme un thermostat.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **II.3 Le Pod, la brique de base** (`fondations/pod/`) : un ou plusieurs conteneurs qui partagent réseau et volumes, et pourquoi on n'en crée presque jamais à la main.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **II.4 Deployments et ReplicaSets** (`fondations/deployments/`) : déployer, passer à l'échelle, mettre à jour sans coupure et revenir en arrière.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **II.5 Services et réseau** (`fondations/services/`) : comment les pods se trouvent entre eux malgré des adresses qui changent.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`

### Partie III — Faire tourner une vraie application (`content/docs/application/`)

- [ ] **III.1 ConfigMaps et Secrets** (`application/configuration/`) : sortir la configuration et les mots de passe de l'image.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **III.2 Le stockage : volumes, PV et PVC** (`application/stockage/`) : garder les données de PostgreSQL quand le pod redémarre.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **III.3 Ingress et exposition vers l'extérieur** (`application/ingress/`) : un nom de domaine et HTTPS pour l'API de la boutique.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **III.4 Health checks** (`application/sondes/`) : sondes liveness, readiness et startup : redémarrer ce qui est bloqué, n'envoyer du trafic qu'à ce qui est prêt.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **III.5 Requests, limits et autoscaling** (`application/ressources/`) : réserver le processeur et la mémoire, et ajouter des pods quand la charge monte (HPA).
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`

### Partie IV — Exploiter au quotidien (`content/docs/exploitation/`)

- [ ] **IV.1 kubectl, les commandes indispensables** (`exploitation/kubectl/`) : lire, filtrer, modifier et suivre les ressources du cluster.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **IV.2 Débugger un pod qui ne démarre pas** (`exploitation/debug/`) : CrashLoopBackOff, ImagePullBackOff, Pending, OOMKilled : lire les symptômes et trouver la cause.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **IV.3 Logs, métriques et observabilité** (`exploitation/observabilite/`) : journaux, Prometheus et Grafana : voir ce qui se passe avant que l'utilisateur ne le signale.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **IV.4 Namespaces, RBAC et sécurité** (`exploitation/securite/`) : isoler les équipes, donner le droit juste, et les bonnes pratiques de sécurité.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`

### Partie V — Industrialiser (`content/docs/industrialisation/`)

- [ ] **V.1 Helm et Kustomize** (`industrialisation/helm-kustomize/`) : paqueter l'application et décliner ses manifestes par environnement.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **V.2 Helmfile** (`industrialisation/helmfile/`) : décrire dans un seul fichier tous les charts d'un environnement, leurs valeurs et leur ordre.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **V.3 CI/CD et GitOps** (`industrialisation/gitops/`) : de la construction de l'image par GitHub Actions au déploiement par Argo CD, en GitOps.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`
- [ ] **V.4 Cloud managé ou on-premise ?** (`industrialisation/cloud/`) : EKS, AKS, GKE ou son propre cluster : ce que l'on délègue et ce que l'on garde.
  - [ ] Plan des trois pages et de l'exercice
  - [ ] Rédaction, schémas, exercice reproductible
  - [ ] Relecture, puis fusion dans `develop`

### Annexes (`content/docs/annexes/`)

- [ ] **A Glossaire** (`annexes/glossaire/`) : le vocabulaire de Kubernetes, démystifié en une phrase par terme.
- [ ] **B Aide-mémoire kubectl** (`annexes/aide-memoire-kubectl/`) : les commandes du quotidien sur une page.
- [ ] **C Monter un labo local** (`annexes/labo-local/`) : kind, minikube ou k3d : un cluster sur son poste pour les exercices.
- [ ] **D Les pièges classiques et les idées reçues** (`annexes/pieges/`) : ce qui surprend tout le monde la première fois.

## Fait

- [x] Plan du livre (5 parties, 21 chapitres, 4 annexes), Helmfile ajouté en V.2
