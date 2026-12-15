---
title: "V.4.3 Managé ou on-premise ?"
weight: 3
---

# V.4.3 Managé ou on-premise ?

## Ce qui reste à vous

Un cloud managé reprend le plan de contrôle, et fournit réseau, disques et
répartiteurs de charge. Reste à savoir quelle part du travail cela
représente. Le labo complet est un bon point de comparaison : il contient,
à petite échelle, ce qu'une équipe installe autour d'un cluster de
production.

## La démonstration

Le script [`demo.sh`](demo.sh) range les pods du **labo complet** en trois
groupes, selon ce que deviendrait chacun sur EKS, AKS ou GKE, avec la
mémoire qu'ils utilisent (`kubectl top`). Il ne fait que lire. Sortie
complète : [`resultats.txt`](resultats.txt).

```text
== 1. Ce qui disparaît de vos nœuds : le plan de contrôle
  kube-system                     4 pods   3370 Mi

== 2. Dans le cluster, fourni et mis à jour par le cloud
  calico-system                  11 pods    920 Mi
  kube-system                     6 pods    190 Mi
  metallb-system                  4 pods    210 Mi
  nfs-provisioner                 1 pod      16 Mi
  tigera-operator                 1 pod     169 Mi
```

Le premier groupe quitte vos machines : etcd et le serveur d'API, à eux
seuls 3,3 Gi. Le second reste dans le cluster, sous d'autres noms (VPC CNI,
Azure CNI ou Dataplane V2 pour le réseau, les pilotes CSI du cloud pour
les disques, CoreDNS et kube-proxy), mais c'est le cloud qui les fournit
et les met à jour avec le cluster.

```text
== 3. À vous, sur tous les clouds
  argocd                          7 pods   1006 Mi
  cert-manager                    3 pods    135 Mi
  cicd                            1 pod      16 Mi
  external-dns                    1 pod      55 Mi
  external-secrets                3 pods    148 Mi
  flux-system                     7 pods    236 Mi
  istio-system                    3 pods    267 Mi
  keda                            3 pods    105 Mi
  keycloak                        2 pods    669 Mi
  kube-system                     3 pods     95 Mi
  monitoring                     15 pods   2895 Mi
  tetragon                        4 pods    741 Mi
  traefik                         1 pod      65 Mi
  trivy-system                    1 pod     429 Mi
  vault-secrets-operator-system   1 pod      36 Mi
  velero                          4 pods    338 Mi
```

Tout le reste : GitOps, certificats, secrets, observabilité, sécurité,
sauvegardes, mise à l'échelle (KEDA et l'autoscaler vertical, les trois
pods de `kube-system`). Les clouds proposent des équivalents pour une
partie (Prometheus managé, sauvegardes, coffres de secrets, Argo CD ou
Flux en module) ; on les choisit et on les configure, et l'on dépend alors
un peu plus du fournisseur.

```text
== 4. Le bilan
    4 pods   3370 Mi   28 %  plan de contrôle
   23 pods   1505 Mi   12 %  modules du cloud
   59 pods   7236 Mi   60 %  à vous
   86 pods  12111 Mi  100 %  total
```

Un cloud managé reprend 40 % de la mémoire du labo, et les composants les
plus délicats : etcd, les certificats, les mises à jour du plan de
contrôle. Mais **60 % de la plateforme reste à vous**, et les deux tiers
des pods. Le chiffre dépend du labo, chargé d'outils ; la proportion, elle,
se retrouve partout : un cluster managé n'est pas une plateforme livrée
clés en main.

## Ce que coûte un plan de contrôle

Les nœuds, les disques, les répartiteurs de charge et le trafic sortant se
paient à part, au prix des machines du cloud ; ils font l'essentiel de la
facture. Le plan de contrôle a son propre tarif (pages des fournisseurs,
décembre 2026, en dollars) :

| | Tarif du plan de contrôle | À savoir |
|---|---|---|
| EKS | 0,10 $/h par cluster, environ 73 $/mois | 0,60 $/h en support étendu : une version restée trop longtemps coûte six fois plus |
| AKS | Free : gratuit ; Standard : 0,10 $/h | Free n'a pas d'engagement de disponibilité, pour moins de 10 nœuds ; Premium ajoute le support long terme |
| GKE | 0,10 $/h par cluster | un crédit de 74,40 $/mois paie un cluster zonal ou Autopilot ; en Autopilot, on paie les pods et non les nœuds |

Créer un cluster est une commande, à lancer avec un compte du cloud (le
livre ne la lance pas) :

```bash
eksctl create cluster --name boutique --region eu-west-3 --nodes 3
az aks create -g boutique -n boutique --tier standard --node-count 3 \
  --enable-oidc-issuer --enable-workload-identity
gcloud container clusters create-auto boutique --region europe-west9
```

En production, on écrit plutôt le cluster en Terraform ou OpenTofu, dans
un dépôt : le cluster devient, comme la boutique, une description dans git.

## Managé ou on-premise : lequel choisir

| | Cloud managé (EKS, AKS, GKE) | On-premise (kubeadm, distribution) |
|---|---|---|
| Plan de contrôle | fourni, hautement disponible, mis à jour par le cloud | trois nœuds, etcd, sauvegardes : à vous |
| Mises à jour | une commande ou un canal automatique | `kubeadm upgrade`, nœud par nœud, chaque année au moins |
| Réseau, disques, LoadBalancer | ceux du cloud, élastiques | à choisir et à faire tourner (Calico, MetalLB, Ceph, NFS…) |
| Capacité | des nœuds en quelques minutes, au besoin | des machines à acheter à l'avance |
| Coût | à l'usage ; cher sur une charge stable et lourde | investissement, puis coût fixe ; une équipe pour l'exploiter |
| Données | chez le fournisseur, dans la région choisie | chez soi |
| Dépendance | annotations, identités, stockage propres au cloud | aux outils choisis, remplaçables |

Les cas d'usage :

- **Une équipe qui vit déjà dans un cloud** : le Kubernetes managé de ce
  cloud, sans hésiter. Monter soi-même un plan de contrôle sur des VM du
  cloud coûte plus de travail pour rien.
- **Des données qui ne doivent pas sortir de chez soi** (santé, défense,
  exigences de souveraineté), ou un site isolé du réseau : on-premise, de
  préférence avec une distribution qui fait le travail de kubeadm à votre
  place (OpenShift, RKE2, Talos, k0s).
- **Une charge stable et lourde, des machines déjà là** : l'on-premise
  revient moins cher, à condition d'avoir l'équipe pour l'exploiter.
- **Entre les deux** : les clouds proposent leur Kubernetes sur vos
  machines (EKS Anywhere, AKS activé par Azure Arc, Google Distributed
  Cloud), avec leurs outils et leur facture.

Dans tous les cas, la boutique elle-même change peu : une StorageClass,
quelques annotations, un ServiceAccount relié à une identité. Ce qui se
dépose dans un overlay Kustomize ou un fichier de valeurs Helm par cloud
([chapitre V.1](../../helm-kustomize/)), sans toucher au reste.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ranger autrement : quels outils du troisième groupe remplaceriez-vous
   par l'offre managée de votre cloud, et que perdriez-vous à le faire ?
3. Avec le calculateur de prix d'un cloud, estimer le coût mensuel de la
   boutique en production : un cluster, trois nœuds de 4 Go, un disque de
   10 Go, un répartiteur de charge. Quelle part revient au plan de
   contrôle ?

## Ce qu'il faut retenir du chapitre

- **Un cloud managé reprend le plan de contrôle** : etcd, le serveur
  d'API, leurs certificats d'un an et leur haute disponibilité ; les mises
  à jour deviennent une commande ou un canal automatique (V.4.1).
- **La même API, d'autres implémentations** : stockage (pilotes CSI,
  disques par zone), LoadBalancer (annotations), Ingress (classes) et
  identité des pods changent d'un cloud à l'autre (V.4.2).
- **Une annotation inconnue passe sans bruit** : le labo accepte les
  manifestes des trois clouds ; seul le vrai cloud dit s'ils sont justes
  (V.4.2).
- **L'identité sans mot de passe** : IRSA ou Pod Identity, Workload
  Identity Azure ou GKE relient un ServiceAccount à une identité du cloud,
  par des jetons signés par le cluster (V.4.2).
- **La plateforme reste à vous** : 60 % de la mémoire et les deux tiers
  des pods du labo, GitOps, secrets, observabilité, sécurité, sauvegardes
  (V.4.3).
- **Managé si l'on vit dans un cloud, on-premise si les données ou la
  charge l'exigent**, avec une distribution plutôt que kubeadm seul (V.4.3).
