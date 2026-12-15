---
title: K8s Demystified
bookToC: false
---

# K8s Demystified

*Kubernetes expliqué aux collègues qui n'en ont jamais fait, du pourquoi au comment.*

## Préface

Ce livre rend Kubernetes accessible à ceux qui n'en ont jamais fait :
développeurs, ops et profils techniques à l'aise avec la ligne de commande.
Il ne demande aucun prérequis sur Kubernetes.

On part du *pourquoi* avant le *comment*. Le livre compte cinq parties, et
chacune s'appuie sur la précédente : comprendre le problème, poser les
fondations, faire tourner une vraie application, l'exploiter au quotidien,
puis industrialiser son déploiement.

**Le fil rouge.** La même petite application, l'API de la boutique en ligne
et sa base PostgreSQL, est déployée tout au long du livre. Chaque chapitre
l'enrichit d'un cran : un pod, puis un déploiement, un service, sa
configuration, son stockage, son exposition, ses sondes, jusqu'à un
déploiement GitOps.

**Les images.** Le cluster est un port, les nodes sont les navires, les pods
les conteneurs qu'on y charge, et le control plane la capitainerie qui décide
où chaque conteneur embarque. Le modèle déclaratif fonctionne comme un
thermostat : on règle la température voulue, et le système corrige l'écart.

**Chaque chapitre suit le même format** : le concept, un schéma, un exercice
pratique sur un cluster local, puis « ce qu'il faut retenir ». Les exercices
se font sur un labo monté sur son poste : un labo léger pour les parties I et
II, un labo complet, avec la plateforme d'une entreprise, pour les parties III
à V (voir l'[annexe C](docs/annexes/labo-local/)).

## Table des matières

Les chapitres paraissent un à un : un chapitre sans lien est en préparation.

### [Partie I — Comprendre le pourquoi](docs/pourquoi/)

*Avant toute commande, comprendre quel problème Kubernetes résout.*

- **I.1** [Des serveurs aux conteneurs](docs/pourquoi/serveurs-conteneurs/) : le problème que Kubernetes résout : dépendances, environnements, densité.
- **I.2** [Docker en 20 minutes](docs/pourquoi/docker/) : images, conteneurs, registres : de quoi construire et lancer l'API de la boutique.
- **I.3** [L'orchestration](docs/pourquoi/orchestration/) : pourquoi un seul conteneur ne suffit pas : pannes, montée en charge, mises à jour.

### [Partie II — Les fondations](docs/fondations/)

*Les concepts de base, sans lesquels le reste n'a pas de sens.*

- **II.1** [L'architecture d'un cluster](docs/fondations/architecture/) : control plane, nodes, etcd, kubelet : qui fait quoi dans le port.
- **II.2** [Le modèle déclaratif](docs/fondations/declaratif/) : on décrit l'état voulu, Kubernetes s'occupe d'y arriver, comme un thermostat.
- **II.3** [Le Pod, la brique de base](docs/fondations/pod/) : un ou plusieurs conteneurs qui partagent réseau et volumes, et pourquoi on n'en crée presque jamais à la main.
- **II.4** [Deployments et ReplicaSets](docs/fondations/deployments/) : déployer, passer à l'échelle, mettre à jour sans coupure et revenir en arrière.
- **II.5** [Services et réseau](docs/fondations/services/) : comment les pods se trouvent entre eux malgré des adresses qui changent.

### [Partie III — Faire tourner une vraie application](docs/application/)

*D'un pod isolé à une application complète, configurée et exposée.*

- **III.1** [ConfigMaps et Secrets](docs/application/configuration/) : sortir la configuration et les mots de passe de l'image.
- **III.2** [Le stockage : volumes, PV et PVC](docs/application/stockage/) : garder les données de PostgreSQL quand le pod redémarre.
- **III.3** [Ingress et exposition vers l'extérieur](docs/application/ingress/) : un nom de domaine et HTTPS pour l'API de la boutique.
- **III.4** [Health checks : liveness, readiness, startup](docs/application/sondes/) : sondes liveness, readiness et startup : redémarrer ce qui est bloqué, n'envoyer du trafic qu'à ce qui est prêt.
- **III.5** [Requests, limits et autoscaling](docs/application/ressources/) : réserver le processeur et la mémoire, et ajouter des pods quand la charge monte (HPA).
- **III.6** [Volumes et systèmes de fichiers en détail](docs/application/volumes/) : ce que voit un conteneur de ses fichiers, d'où ils viennent, et qui peut les écrire.
- **III.7** [Traefik en détail](docs/application/traefik/) : routes, middlewares, certificats, TLS mutuel.

### [Partie IV — Exploiter au quotidien](docs/exploitation/)

*Les réflexes pour diagnostiquer, surveiller et sécuriser un cluster.*

- **IV.1** [kubectl, les commandes indispensables](docs/exploitation/kubectl/) : lire, filtrer, modifier et suivre les ressources du cluster.
- **IV.2** [Débugger un pod qui ne démarre pas](docs/exploitation/debug/) : CrashLoopBackOff, ImagePullBackOff, Pending, OOMKilled : lire les symptômes et trouver la cause.
- **IV.3** [Logs, métriques et observabilité](docs/exploitation/observabilite/) : journaux, Prometheus et Grafana : voir ce qui se passe avant que l'utilisateur ne le signale.
- **IV.4** [Namespaces, RBAC et sécurité](docs/exploitation/securite/) : isoler les équipes, donner le droit juste, et les bonnes pratiques de sécurité.
- **IV.5** [Service mesh avec Istio](docs/exploitation/istio/) : chiffrer, router et observer les appels entre services, et ce que coûte un maillage.
- **IV.6** [Les traces : OpenTelemetry et Tempo](docs/exploitation/traces/) : suivre une requête de la boutique jusque dans la base, trouver où passe le temps, échantillonner.

### [Partie V — Industrialiser](docs/industrialisation/)

*Déployer de façon reproductible, en production.*

- **V.1** [Helm et Kustomize](docs/industrialisation/helm-kustomize/) : paqueter l'application et décliner ses manifestes par environnement.
- **V.2** [Helmfile](docs/industrialisation/helmfile/) : décrire dans un seul fichier tous les charts d'un environnement, leurs valeurs et leur ordre.
- **V.3** [CI/CD et GitOps](docs/industrialisation/gitops/) : de la construction de l'image par GitHub Actions au déploiement par Argo CD, en GitOps.
- **V.4** [Cloud managé ou on-premise ?](docs/industrialisation/cloud/) : EKS, AKS, GKE ou son propre cluster : ce que l'on délègue et ce que l'on garde.
- **V.5** [Secrets externes avec External Secrets Operator](docs/industrialisation/external-secrets/) : garder les mots de passe dans Vault, hors de git, et les recopier en Secrets ; puis des identifiants PostgreSQL créés par Vault, à durée de vie.
- **V.6** [Helmfile dans Argo CD](docs/industrialisation/argocd-helmfile/) : faire lire un helmfile à Argo CD par un plugin, et ce que l'on y perd.
- **V.7** [Flux CD, l'autre GitOps](docs/industrialisation/flux/) : le même GitOps par des contrôleurs, avec de vraies releases Helm ; Argo CD ou Flux.
- **V.8** [Écrire un opérateur](docs/industrialisation/operateur/) : une ressource Boutique et son contrôleur en Go ; réconciliation, statut, finaliseur.

### [Annexes](docs/annexes/)

- **A** [Glossaire](docs/annexes/glossaire/) : le vocabulaire de Kubernetes, démystifié en une phrase par terme.
- **B** [Aide-mémoire kubectl](docs/annexes/aide-memoire-kubectl/) : les commandes du quotidien sur une page.
- **C** [Monter un labo local](docs/annexes/labo-local/) : le labo léger (minikube) des parties I et II, le labo complet (k8s-provisioner) des parties III à V.
- **D** [Les pièges classiques et les idées reçues](docs/annexes/pieges/) : ce qui surprend tout le monde la première fois.
- **E** [Kubernetes, une API avant tout : rusternetes](docs/annexes/rusternetes/) : une réimplémentation de Kubernetes en Rust, dans sa propre VM ; la boutique telle quelle, la console, les écarts.
- **F** [Installer le plugin Helmfile d'Argo CD](docs/annexes/argocd-helmfile/) : le conteneur annexe du repo-server, le vérifier, le dépanner (chapitre V.6).
- **G** [Redémarrer quand la configuration change : Reloader](docs/annexes/reloader/) : un ConfigMap ou un Secret modifié, et les pods qui l'utilisent redémarrent d'eux-mêmes (chapitres III.1 et V.5).

Le sommaire est toujours visible dans la marge de gauche : un clic sur une
partie l'ouvre, et les liens en bas de page mènent au chapitre précédent ou
suivant.
