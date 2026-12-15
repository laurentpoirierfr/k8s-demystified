---
title: "A.2 Faire tourner l'application"
weight: 2
---

# A.2 Faire tourner l'application

Les termes des parties III et IV : configurer la boutique, lui donner des
disques, l'exposer, la dimensionner, l'observer, la sécuriser.

## Configuration et stockage

- **ConfigMap** : des réglages non secrets, passés au pod en variables
  d'environnement ou en fichiers. [III.1](../../../application/configuration/)
- **CSI** (Container Storage Interface) : l'interface par laquelle un
  pilote de stockage (NFS, disques d'un cloud) crée et monte les volumes.
  [III.2](../../../application/stockage/)
- **Downward API** : donner au pod des informations sur lui-même (nom,
  espace de noms, limites) en variables ou en fichiers.
  [III.6](../../../application/volumes/)
- **`emptyDir`** : un dossier vide créé avec le pod, et effacé avec lui ;
  en mémoire avec `medium: Memory`. [III.6](../../../application/volumes/)
- **Mode d'accès** : qui peut monter un volume : un nœud
  (`ReadWriteOnce`), un seul pod (`ReadWriteOncePod`), plusieurs nœuds
  (`ReadWriteMany`). [III.6](../../../application/volumes/)
- **PersistentVolume (PV)** : un volume réel, disque ou partage réseau,
  disponible dans le cluster. [III.2](../../../application/stockage/)
- **PersistentVolumeClaim (PVC)** : la demande d'un volume par une
  application (taille, mode d'accès, classe) ; Kubernetes la lie à un PV.
  [III.2](../../../application/stockage/)
- **Politique de récupération** (reclaim policy) : ce que devient le PV
  quand la PVC est supprimée : effacé (`Delete`) ou gardé (`Retain`).
  [III.2](../../../application/stockage/)
- **Secret** : une ConfigMap pour les données sensibles ; encodée en
  base64, **pas chiffrée** par défaut. [III.1](../../../application/configuration/)
- **StatefulSet** : l'objet des applications avec état (bases de
  données) : des pods numérotés, chacun avec son nom et son volume.
  [III.2](../../../application/stockage/)
- **StorageClass** : un type de stockage et le pilote qui le crée à la
  demande (provisionnement dynamique). [III.2](../../../application/stockage/)
- **Volume projeté** : un volume qui réunit plusieurs sources (Secret,
  ConfigMap, jeton de ServiceAccount, downward API) dans un même dossier.
  [III.6](../../../application/volumes/)

## Exposer

- **cert-manager** : l'opérateur qui obtient et renouvelle les certificats
  TLS (objet `Certificate`). [III.3](../../../application/ingress/)
- **Contrôleur d'Ingress** : le proxy qui lit les Ingress et route le
  trafic (Traefik dans le labo). [III.3](../../../application/ingress/)
- **Gateway API** : la suite de l'Ingress, qui sépare les rôles : la
  plateforme gère la `Gateway`, les équipes leurs `HTTPRoute`.
  [III.3](../../../application/ingress/)
- **Ingress** : des règles HTTP (nom d'hôte, chemin) qui envoient le
  trafic externe vers des Services. [III.3](../../../application/ingress/)
- **IngressClass** : le contrôleur chargé d'un Ingress.
  [III.3](../../../application/ingress/)
- **IngressRoute, Middleware** : les objets propres à Traefik, pour une
  route et pour ce qu'on lui ajoute (en-têtes, authentification, limite de
  débit). [III.7](../../../application/traefik/)
- **TLS mutuel** (mTLS) : le serveur et le client présentent chacun un
  certificat. [III.7](../../../application/traefik/)

## Sondes et ressources

- **Classe de QoS** : `Guaranteed`, `Burstable` ou `BestEffort`, selon les
  requests et limits ; décide qui est expulsé en premier quand un nœud
  manque de mémoire. [III.5](../../../application/ressources/)
- **Étranglement** (throttling) : un conteneur qui dépasse sa limit de
  processeur est ralenti, pas tué. [III.5](../../../application/ressources/)
- **HorizontalPodAutoscaler (HPA)** : ajuste le nombre de copies selon une
  métrique (processeur, mémoire). [III.5](../../../application/ressources/)
- **KEDA** : ajuste le nombre de copies selon des sources externes (file
  de messages, métriques), jusqu'à zéro (objet `ScaledObject`).
- **Limit** : le plafond d'un conteneur : processeur étranglé au-delà,
  mémoire coupée (`OOMKilled`). [III.5](../../../application/ressources/)
- **`OOMKilled`** : un conteneur tué par le noyau pour avoir dépassé sa
  limit de mémoire, code de sortie 137. [III.5](../../../application/ressources/)
- **PodDisruptionBudget (PDB)** : le nombre minimal de copies à garder
  quand des nœuds sont vidés pour maintenance.
- **Request** : ce qu'un conteneur réserve sur un nœud ; le planificateur
  place le pod d'après elles. [III.5](../../../application/ressources/)
- **Sonde liveness** : vérifie que le conteneur vit encore ; en échec, il
  est **redémarré**. [III.4](../../../application/sondes/)
- **Sonde readiness** : vérifie que le pod peut servir ; en échec, il est
  **retiré** du Service, sans être tué. [III.4](../../../application/sondes/)
- **Sonde startup** : laisse le temps de démarrer, avant les deux autres.
  [III.4](../../../application/sondes/)
- **VerticalPodAutoscaler (VPA)** : recommande, ou applique, les requests
  d'un conteneur d'après sa consommation.

## Exploiter et observer

- **Alertmanager** : reçoit les alertes de Prometheus, les regroupe et les
  envoie (courriel, messagerie). [IV.3](../../../exploitation/observabilite/)
- **Conteneur éphémère** : un conteneur de débogage ajouté à un pod qui
  tourne (`kubectl debug`). [IV.2](../../../exploitation/debug/)
- **Événement** (Event) : un fait daté, écrit par un composant (pod placé,
  image téléchargée, sonde en échec) ; gardé une heure.
  [IV.2](../../../exploitation/debug/)
- **jsonpath, custom-columns** : extraire de `kubectl get` les champs
  voulus. [IV.1](../../../exploitation/kubectl/)
- **Loki, LogQL** : la base des journaux du labo, et son langage de
  requête. [IV.3](../../../exploitation/observabilite/)
- **`managedFields`, server-side apply** : qui a écrit quel champ d'un
  objet ; `apply --server-side` le confie au serveur d'API.
  [IV.1](../../../exploitation/kubectl/)
- **Prometheus, PromQL** : la base des métriques, qui les relève à
  intervalle, et son langage de requête. [IV.3](../../../exploitation/observabilite/)
- **PrometheusRule** : des règles d'alerte, en PromQL, sous forme d'objet.
  [IV.3](../../../exploitation/observabilite/)
- **ServiceMonitor** : dit à Prometheus quels Services relever, sur quel
  port. [IV.3](../../../exploitation/observabilite/)

## Sécuriser et mailler

- **ClusterRole** : un Role valable dans tout le cluster.
  [IV.4](../../../exploitation/securite/)
- **DestinationRule, VirtualService** : les objets d'Istio qui règlent le
  routage (poids, nouvelles tentatives, délais) entre versions d'un
  Service. [IV.5](../../../exploitation/istio/)
- **LimitRange** : les requests et limits par défaut, et les maximums,
  d'un espace de noms. [IV.4](../../../exploitation/securite/)
- **NetworkPolicy** : un pare-feu entre pods, par étiquettes ; sans elle,
  tout pod joint tout pod. [IV.4](../../../exploitation/securite/)
- **PeerAuthentication** : impose (`STRICT`) ou non le mTLS entre les pods
  d'Istio. [IV.5](../../../exploitation/istio/)
- **Pod Security Admission** : refuse les pods trop permissifs selon trois
  niveaux : `privileged`, `baseline`, `restricted`.
  [IV.4](../../../exploitation/securite/)
- **RBAC** : les droits sur l'API : un **Role** liste des verbes sur des
  objets, un **RoleBinding** le donne à un utilisateur ou un
  ServiceAccount. [IV.4](../../../exploitation/securite/)
- **ResourceQuota** : le total de ressources et d'objets permis dans un
  espace de noms. [IV.4](../../../exploitation/securite/)
- **`securityContext`** : l'utilisateur, les droits et le système de
  fichiers d'un conteneur (`runAsUser`, `readOnlyRootFilesystem`).
  [III.6](../../../application/volumes/)
- **ServiceAccount** : l'identité d'un pod auprès de l'API, et, par son
  jeton, auprès d'autres systèmes (Vault, un cloud).
  [IV.4](../../../exploitation/securite/)
- **Service mesh** : des proxys placés devant chaque pod, qui chiffrent,
  mesurent et routent le trafic sans toucher au code (Istio).
  [IV.5](../../../exploitation/istio/)

## Dans le labo

Le script [`demo.sh`](demo.sh) lit, dans le **labo complet**, les objets de
cette page. Sortie complète : [`resultats.txt`](resultats.txt).

```text
== 1. Configurer, stocker
  OBJET                    COURT    API                              ESPACE
  ConfigMap                cm       v1                               oui
  Secret                   -        v1                               oui
  PersistentVolume         pv       v1                               non
  PersistentVolumeClaim    pvc      v1                               oui
  StorageClass             sc       storage.k8s.io/v1                non
  StatefulSet              sts      apps/v1                          oui
```

```text
== 2. Exposer
  OBJET                    COURT    API                              ESPACE
  Ingress                  ing      networking.k8s.io/v1             oui
  IngressClass             -        networking.k8s.io/v1             non
  Gateway                  gtw      gateway.networking.k8s.io/v1     oui
  HTTPRoute                -        gateway.networking.k8s.io/v1     oui
  Certificate              cert     cert-manager.io/v1               oui
  IngressRoute             -        traefik.io/v1alpha1              oui
  Middleware               -        traefik.io/v1alpha1              oui
```

Le labo connaît deux `Gateway` : celle de la Gateway API, et celle
d'Istio (`networking.istio.io`). `kubectl get gateways` en choisit une ;
pour lever le doute, on écrit le groupe : `kubectl get
gateways.gateway.networking.k8s.io`.

```text
== 3. Dimensionner, observer
  OBJET                    COURT    API                              ESPACE
  HorizontalPodAutoscaler  hpa      autoscaling/v2                   oui
  VerticalPodAutoscaler    vpa      autoscaling.k8s.io/v1            oui
  ScaledObject             so       keda.sh/v1alpha1                 oui
  PodDisruptionBudget      pdb      policy/v1                        oui
  ServiceMonitor           smon     monitoring.coreos.com/v1         oui
  PrometheusRule           promrule monitoring.coreos.com/v1         oui
```

```text
== 4. Sécuriser, mailler
  OBJET                    COURT    API                              ESPACE
  ServiceAccount           sa       v1                               oui
  Role                     -        rbac.authorization.k8s.io/v1     oui
  ClusterRole              -        rbac.authorization.k8s.io/v1     non
  RoleBinding              -        rbac.authorization.k8s.io/v1     oui
  ResourceQuota            quota    v1                               oui
  LimitRange               limits   v1                               oui
  NetworkPolicy            netpol   networking.k8s.io/v1             oui
  PeerAuthentication       pa       security.istio.io/v1             oui
  VirtualService           vs       networking.istio.io/v1           oui
  DestinationRule          dr       networking.istio.io/v1           oui
```

Une version `v1alpha1` ou `v1beta1` (Traefik, KEDA) n'est pas un jugement
sur la qualité de l'outil, mais une promesse plus faible : le format de
l'objet peut encore changer d'une version à l'autre.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Le labo connaît aussi deux `NetworkPolicy` : de quel autre groupe vient
   la seconde (`kubectl api-resources | grep -i networkpolic`) ?
3. Pour trois termes de cette page, retrouver le champ correspondant avec
   `kubectl explain` (par exemple `kubectl explain pod.spec.containers.resources`).
