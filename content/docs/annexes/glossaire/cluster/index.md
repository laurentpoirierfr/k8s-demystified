---
title: "A.1 Le cluster et ses objets"
weight: 1
---

# A.1 Le cluster et ses objets

Les termes des parties I et II : ce qu'est un conteneur, de quoi est fait
un cluster, et les objets de base qui font tourner la boutique.

## Conteneurs et images

- **Conteneur** : un processus isolé du reste de la machine (fichiers,
  réseau, processus visibles), qui partage le noyau de son hôte ; ce n'est
  pas une machine virtuelle. [I.1](../../../pourquoi/serveurs-conteneurs/)
- **Couche** : une tranche d'image, produite par une instruction du
  Dockerfile et réutilisée tant que rien ne change avant elle ; l'ordre des
  instructions décide de ce qui se reconstruit. [I.2](../../../pourquoi/docker/)
- **Dockerfile** : la recette d'une image, instruction par instruction.
  [I.2](../../../pourquoi/docker/)
- **Image** : un modèle de conteneur, en lecture seule : un système de
  fichiers en couches et la commande à lancer. [I.2](../../../pourquoi/docker/)
- **Image distroless** : une image sans shell ni gestionnaire de paquets,
  qui ne contient que le programme et ses dépendances.
  [I.2](../../../pourquoi/docker/)
- **Multi-étapes (construction)** : un Dockerfile qui compile dans une
  image et ne recopie que le résultat dans une autre, petite.
  [I.2](../../../pourquoi/docker/)
- **Registre** : le dépôt d'où les nœuds téléchargent les images
  (`ghcr.io`, `docker.io`…). [I.2](../../../pourquoi/docker/)
- **Runtime de conteneurs** : le logiciel qui lance les conteneurs sur un
  nœud, à la demande du kubelet (CRI-O dans le labo, containerd ailleurs).
  [II.1](../../../fondations/architecture/)
- **Tag** : le nom d'une version d'image (`boutique:0.4.0`) ; il peut être
  déplacé, contrairement à l'**empreinte** (`@sha256:…`), qui désigne un
  contenu exact. [I.2](../../../pourquoi/docker/)

## Le cluster

- **Cluster** : un ensemble de machines gérées ensemble par Kubernetes, qui
  y place les conteneurs. [II.1](../../../fondations/architecture/)
- **Contrôleur** : une boucle qui compare l'état voulu à l'état réel, et
  agit pour les rapprocher ; Kubernetes en compte des dizaines.
  [II.2](../../../fondations/declaratif/) ; en écrire un :
  [V.8.2](../../../industrialisation/operateur/reconcilier/)
- **CRD (CustomResourceDefinition)** : un nouveau type d'objet ajouté à
  l'API de Kubernetes ; avec le contrôleur qui le fait vivre, c'est un
  **opérateur**. [II.1](../../../fondations/architecture/),
  [V.8](../../../industrialisation/operateur/) ; le code Go : [Go
  Demystified, chapitre V.16](https://laurentpoirierfr.github.io/golang-demystified/docs/approfondissements/kubernetes/)
- **Finaliseur (finalizer)** : un nom dans `metadata.finalizers` ; tant
  qu'il y est, l'objet n'est pas supprimé, seulement daté
  (`deletionTimestamp`), le temps qu'un contrôleur fasse son ménage.
  [V.8.3](../../../industrialisation/operateur/cycle-de-vie/)
- **etcd** : la base clé-valeur où le serveur d'API garde tout l'état du
  cluster. [II.1](../../../fondations/architecture/)
- **Gestionnaire de contrôleurs** (`kube-controller-manager`) : le
  processus qui fait tourner les contrôleurs de base (ReplicaSet, nœuds,
  points d'accès…). [II.1](../../../fondations/architecture/)
- **kubeconfig** : le fichier qui dit à `kubectl` à quel cluster parler, et
  avec quelle identité ; un **contexte** y associe cluster, utilisateur et
  espace de noms. [IV.1](../../../exploitation/kubectl/)
- **kubelet** : l'agent de chaque nœud ; il lance les conteneurs des pods
  qui lui sont attribués et rend compte de leur état.
  [II.1](../../../fondations/architecture/)
- **kube-proxy** : le composant de chaque nœud qui traduit les Services en
  règles réseau. [II.5](../../../fondations/services/)
- **Nœud** : une machine du cluster, physique ou virtuelle, qui fait
  tourner des pods. [II.1](../../../fondations/architecture/)
- **Orchestrateur** : le logiciel qui décide où tournent les conteneurs, les
  relance, les déplace et les met à jour à la place d'un humain.
  [I.3](../../../pourquoi/orchestration/)
- **Plan de contrôle** : le cerveau du cluster : serveur d'API, etcd,
  planificateur, gestionnaire de contrôleurs.
  [II.1](../../../fondations/architecture/)
- **Planificateur** (`kube-scheduler`) : le composant qui choisit un nœud
  pour chaque nouveau pod. [II.1](../../../fondations/architecture/)
- **Serveur d'API** (`kube-apiserver`) : la porte d'entrée unique du
  cluster ; tout le monde, `kubectl` comme les contrôleurs, passe par lui.
  [II.1](../../../fondations/architecture/)

## Le modèle déclaratif

- **Annotation** : une information libre attachée à un objet, lue par des
  outils, jamais utilisée pour sélectionner. [II.2](../../../fondations/declaratif/)
- **`apply`** : envoyer l'état voulu, que l'objet existe ou non ; Kubernetes
  calcule la différence. [II.2](../../../fondations/declaratif/)
- **Déclaratif** : on décrit l'état voulu, et le cluster s'y conforme ; à
  l'opposé de l'**impératif**, où l'on donne des ordres (`create`,
  `scale`). [II.2](../../../fondations/declaratif/)
- **Espace de noms** (namespace) : un dossier logique pour les objets ; les
  noms y sont uniques, les droits et quotas s'y appliquent.
  [II.2](../../../fondations/declaratif/)
- **Étiquette** (label) : une paire clé-valeur attachée à un objet ; les
  **sélecteurs** s'en servent pour désigner un ensemble d'objets.
  [II.2](../../../fondations/declaratif/)
- **Manifeste** : un fichier YAML qui décrit un ou plusieurs objets.
  [II.2](../../../fondations/declaratif/)
- **Réconciliation** : le travail d'un contrôleur qui ramène l'état réel à
  l'état voulu, en boucle. [II.2](../../../fondations/declaratif/)
- **`spec` et `status`** : ce que l'on veut, écrit par nous ; ce qui est,
  écrit par les contrôleurs. [II.2](../../../fondations/declaratif/)

## Pods et Deployments

- **`CrashLoopBackOff`** : un conteneur qui s'arrête, relancé avec une
  attente de plus en plus longue, jusqu'à cinq minutes.
  [II.3](../../../fondations/pod/)
- **Conteneur d'initialisation** (init container) : un conteneur qui doit
  se terminer avec succès avant que les conteneurs du pod ne démarrent.
  [II.3](../../../fondations/pod/)
- **DaemonSet** : un pod sur chaque nœud (agents de journaux, réseau…).
  [II.4](../../../fondations/deployments/)
- **Deployment** : l'objet qui fait tourner une application sans état :
  nombre de copies, image, stratégie de mise à jour ; il gère des
  ReplicaSets. [II.4](../../../fondations/deployments/)
- **Job, CronJob** : un pod qui doit aller au bout puis s'arrêter ; le
  même, lancé à heure fixe.
- **Mise à jour progressive** (rolling update) : remplacer les copies par
  lots, réglés par `maxSurge` et `maxUnavailable`, sans interrompre le
  service. [II.4](../../../fondations/deployments/)
- **Pod** : la plus petite unité que Kubernetes place : un ou plusieurs
  conteneurs qui partagent une adresse IP et des volumes.
  [II.3](../../../fondations/pod/)
- **ReplicaSet** : le contrôleur qui garde un nombre donné de pods
  identiques ; un Deployment en crée un par version.
  [II.4](../../../fondations/deployments/)
- **Retour arrière** (rollback) : revenir au ReplicaSet précédent
  (`kubectl rollout undo`). [II.4](../../../fondations/deployments/)
- **Sidecar** : un conteneur d'appoint, dans le même pod que l'application
  (proxy, collecte de journaux). [II.3](../../../fondations/pod/)

## Services et réseau

- **ClusterIP** : l'adresse virtuelle et stable d'un Service, joignable
  depuis le cluster seulement. [II.5](../../../fondations/services/)
- **CoreDNS** : le DNS du cluster ; il donne à chaque Service le nom
  `<service>.<espace>.svc.cluster.local`. [II.5](../../../fondations/services/)
- **EndpointSlice** : la liste des adresses des pods prêts derrière un
  Service, tenue à jour par un contrôleur. [II.5](../../../fondations/services/)
- **LoadBalancer** : un Service qui reçoit une adresse externe, fournie par
  le cloud ou, dans le labo, par MetalLB. [II.5](../../../fondations/services/)
- **NodePort** : un Service ouvert sur un même port de chaque nœud.
  [II.5](../../../fondations/services/)
- **Service** : un nom et une adresse stables devant un ensemble de pods
  qui changent ; il répartit les connexions entre les copies prêtes.
  [II.5](../../../fondations/services/)
- **Service sans tête** (headless, `clusterIP: None`) : un Service sans
  adresse virtuelle, dont le nom DNS donne directement les adresses des
  pods. [III.2](../../../application/stockage/)

## Dans le labo

Le script [`demo.sh`](demo.sh) lit, dans le **labo complet**, les objets de
cette page. Sortie complète : [`resultats.txt`](resultats.txt).

```text
== 1. Les objets de cette page
  OBJET                    COURT    API                              ESPACE
  Namespace                ns       v1                               non
  Node                     no       v1                               non
  Pod                      po       v1                               oui
  ReplicaSet               rs       apps/v1                          oui
  Deployment               deploy   apps/v1                          oui
  DaemonSet                ds       apps/v1                          oui
  Job                      -        batch/v1                         oui
  CronJob                  cj       batch/v1                         oui
  Service                  svc      v1                               oui
  EndpointSlice            -        discovery.k8s.io/v1              oui
  Event                    ev       v1                               oui
  Lease                    -        coordination.k8s.io/v1           oui
  CustomResourceDefinition crd      apiextensions.k8s.io/v1          non
```

La colonne **COURT** donne l'abréviation acceptée par `kubectl` :
`kubectl get deploy,svc`. **API** est le groupe et la version à écrire dans
`apiVersion` ; les objets du groupe de base n'ont que `v1`. **ESPACE** dit
si l'objet vit dans un espace de noms : un nœud, un espace de noms ou une
CRD appartiennent au cluster entier.

```text
== 2. Ce que le labo connaît
  types d'objets : 268, dont 195 ajoutés par des CRD
  groupes d'API : 54
```

Les trois quarts des types d'objets du labo ne viennent pas de Kubernetes,
mais des outils installés (cert-manager, Istio, Argo CD, Flux, Prometheus…),
par des CRD : c'est ainsi que Kubernetes s'étend.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Trouver avec `kubectl explain deployment.spec.strategy` le sens de
   `maxSurge`, sans quitter le terminal.
3. Lister les CRD ajoutées par cert-manager (`kubectl get crd | grep
   cert-manager`), et dire, pour chacune, en une phrase ce qu'elle décrit.
