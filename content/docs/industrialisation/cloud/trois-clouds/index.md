---
title: "V.4.2 La boutique sur EKS, AKS et GKE"
weight: 2
---

# V.4.2 La boutique sur EKS, AKS et GKE

## La même API, d'autres implémentations

Un Deployment, un Service, un ConfigMap s'écrivent de la même façon sur
les trois clouds et dans le labo : c'est la promesse de Kubernetes. Les
différences se logent là où le cluster touche l'infrastructure :

- **le stockage** : une `StorageClass` nomme un **pilote CSI**, propre à
  chaque cloud, qui crée les disques ;
- **l'exposition** : un Service `type: LoadBalancer` réserve un
  répartiteur de charge du cloud, réglé par des **annotations** ; un
  Ingress choisit sa **classe**, donc son contrôleur ;
- **l'identité** : un pod qui lit un secret du cloud ou écrit dans un
  bucket prouve qui il est par son **ServiceAccount**, relié à une identité
  du cloud.

La boutique est décrite trois fois, une par cloud : [`eks.yaml`](eks.yaml),
[`aks.yaml`](aks.yaml), [`gke.yaml`](gke.yaml). Chaque fichier contient
une StorageClass, un volume pour PostgreSQL, un ServiceAccount, un pod, un
Service et un Ingress. Les rôles et comptes des annotations sont fictifs.

| | EKS (AWS) | AKS (Azure) | GKE (Google) |
|---|---|---|---|
| Pilote CSI | `ebs.csi.aws.com` (module à ajouter) | `disk.csi.azure.com` | `pd.csi.storage.gke.io` |
| Classe livrée | `gp2` ; `gp3` à créer | `managed-csi`, `managed-csi-premium` | `standard-rwo`, `premium-rwo` |
| LoadBalancer | AWS Load Balancer Controller | Azure Load Balancer | Cloud Load Balancing |
| Classe d'Ingress | `alb` | `webapprouting.kubernetes.azure.com` | `gce` |
| Identité des pods | IRSA ou EKS Pod Identity | Workload Identity Azure | Workload Identity GKE |

## La démonstration

Le script [`demo.sh`](demo.sh) applique les trois descriptions au **labo
complet**, où aucun cloud ne répond, puis regarde ce qui se passe. Aucun
cloud n'est appelé. Sortie complète : [`resultats.txt`](resultats.txt).

**Appliquer les trois descriptions** :

```text
$ kubectl apply -f eks.yaml
  storageclass.storage.k8s.io/gp3 created
  serviceaccount/boutique-eks created
  persistentvolumeclaim/donnees-eks created
  pod/boutique-eks created
  service/boutique-eks created
  ingress.networking.k8s.io/boutique-eks created
```

L'API accepte tout, pour les trois clouds : ce ne sont que des objets
Kubernetes standard. Une annotation inconnue n'est pas une erreur, et une
StorageClass peut nommer un pilote qui n'existe pas. Le serveur d'API
enregistre ; ce sont des contrôleurs, absents ici, qui devraient agir.

## Le stockage

Le volume de PostgreSQL, sur EKS :

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: gp3
provisioner: ebs.csi.aws.com      # le pilote CSI d'AWS : des disques EBS
parameters:
  type: gp3
volumeBindingMode: WaitForFirstConsumer
allowVolumeExpansion: true
```

`WaitForFirstConsumer` attend que le pod soit placé pour créer le disque :
un disque EBS, Azure ou Google vit dans **une zone**, et doit être créé
dans celle du nœud. Dans le labo :

```text
== 2. Le stockage
  CLASSE                PILOTE
  gp3                   ebs.csi.aws.com
  managed-csi-premium   disk.csi.azure.com
  standard-rwo          pd.csi.storage.gke.io
  OBJET          ÉTAT
  donnees-aks    Pending
  donnees-eks    Pending
  donnees-gke    Pending
  boutique-aks   Pending
  boutique-eks   Pending
  boutique-gke   Pending
  donnees-eks : attend le pilote ebs.csi.aws.com
  donnees-aks : attend le pilote disk.csi.azure.com
  donnees-gke : attend le pilote pd.csi.storage.gke.io
```

Les volumes attendent un pilote qui ne viendra pas, et les pods attendent
leur volume. Sur le cloud, le disque serait créé en quelques secondes. Une
conséquence à retenir : si le nœud meurt, le pod ne peut renaître que dans
**la même zone**, là où est son disque ; un cluster réparti sur trois
zones a besoin de nœuds dans chacune. Le NFS du labo (chapitre
[III.2](../../../application/stockage/)) n'a pas cette contrainte, mais il
n'a pas non plus la sûreté d'un disque répliqué par le cloud.

## LoadBalancer et Ingress

Le Service de la boutique, réglé pour chaque cloud par des annotations :

```yaml
# EKS : un Network Load Balancer, créé par AWS Load Balancer Controller
service.beta.kubernetes.io/aws-load-balancer-type: external
service.beta.kubernetes.io/aws-load-balancer-scheme: internet-facing
# AKS : un nom DNS boutique.<région>.cloudapp.azure.com
service.beta.kubernetes.io/azure-dns-label-name: boutique
# GKE : un répartiteur de charge réseau par services de backend
cloud.google.com/l4-rbs: enabled
```

```text
== 3. LoadBalancer et Ingress
  SERVICE        ADRESSE
  boutique-aks   192.168.56.203
  boutique-eks   192.168.56.202
  boutique-gke   192.168.56.204
  INGRESS        CLASSE                               ADRESSE
  boutique-aks   webapprouting.kubernetes.azure.com   <none>
  boutique-eks   alb                                  <none>
  boutique-gke   gce                                  <none>
  classes d'Ingress du labo : traefik
```

Les trois Services ont une adresse : MetalLB répond à tout Service
`LoadBalancer`, et ignore les annotations des clouds. Le manifeste
« marche », mais rien de ce que disent ses annotations n'est appliqué :
une différence silencieuse, que seul un test sur le vrai cloud révèle. Les
Ingress, eux, n'ont pas d'adresse : leurs classes nomment des contrôleurs
absents du labo, qui n'a que Traefik
([chapitre III.7](../../../application/traefik/)).

Sur EKS, le contrôleur `alb` et les annotations `aws-load-balancer-*` sont
ceux d'**AWS Load Balancer Controller**, un module à installer (sauf en
mode Auto d'EKS). Sur AKS et GKE, le cloud gère lui-même les Services
`LoadBalancer`, et propose un contrôleur d'Ingress intégré.

## L'identité des pods

La boutique de production lirait ses secrets dans le coffre du cloud
(Secrets Manager, Key Vault, Secret Manager), par External Secrets
Operator ([chapitre V.5](../../external-secrets/)) ou directement. Il lui
faut une identité, **sans mot de passe** : son ServiceAccount est relié à
une identité du cloud.

```yaml
# EKS (IRSA) : le rôle IAM que prend le pod
eks.amazonaws.com/role-arn: arn:aws:iam::111122223333:role/boutique
# AKS : l'identité gérée Azure, plus l'étiquette
#   azure.workload.identity/use: "true" sur le pod
azure.workload.identity/client-id: 00000000-0000-0000-0000-000000000000
# GKE : le compte de service Google
iam.gke.io/gcp-service-account: boutique@projet.iam.gserviceaccount.com
```

Le mécanisme est le même partout, et c'est celui de Vault au chapitre V.5 :
Kubernetes signe un jeton pour le ServiceAccount, le cloud fait confiance
à l'émetteur de ce jeton (le cluster), et l'échange contre des droits
temporaires. Pour que le pod trouve ce jeton, un **webhook** du cloud
modifie le pod à sa création : variables `AWS_ROLE_ARN` et
`AWS_WEB_IDENTITY_TOKEN_FILE` et volume `aws-iam-token` sur EKS,
`AZURE_CLIENT_ID` et `AZURE_FEDERATED_TOKEN_FILE` sur AKS. GKE n'injecte
rien : un serveur de métadonnées, sur chaque nœud, répond à la place de
celui de Google. Dans le labo :

```text
== 4. L'identité des pods
  boutique-eks : variables aucune ; volumes kube-api-access-8zps4
  boutique-aks : variables aucune ; volumes kube-api-access-l8cls
  boutique-gke : variables aucune ; volumes kube-api-access-5lk5g
```

Aucun webhook, rien d'injecté : les pods n'ont que le jeton ordinaire de
leur ServiceAccount. Le SDK du cloud, dans la boutique, ne trouverait
aucune identité. **EKS Pod Identity**, plus récent qu'IRSA, se passe
d'annotation : l'association entre ServiceAccount et rôle se déclare côté
AWS (`aws eks create-pod-identity-association`), et un agent sur chaque
nœud fournit les droits.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter à [`eks.yaml`](eks.yaml) un Service `LoadBalancer` interne
   (annotation `aws-load-balancer-scheme: internal`). Qu'en fait le labo ?
   Comment vérifier qu'une annotation est correcte sans cluster EKS ?
3. Lire `kubectl get --raw /.well-known/openid-configuration` dans le
   labo : c'est l'émetteur auquel un cloud ferait confiance pour les jetons
   des ServiceAccounts. Pourquoi faut-il qu'il soit joignable depuis le
   cloud ?
