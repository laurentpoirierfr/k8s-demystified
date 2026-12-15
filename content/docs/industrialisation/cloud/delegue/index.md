---
title: "V.4.1 Ce que l'on délègue"
weight: 1
---

# V.4.1 Ce que l'on délègue

## Le plan de contrôle, d'abord

Un cluster Kubernetes ([chapitre II.1](../../../fondations/architecture/)),
c'est un **plan de contrôle** (le serveur d'API,
etcd qui garde tout l'état, l'ordonnanceur, le gestionnaire de contrôleurs)
et des **nœuds** qui font tourner les pods. Dans le labo, kubeadm a installé
le plan de contrôle sur la VM `controlplane`, comme des pods « statiques »
que le kubelet lance à partir de fichiers. Tout ce qui s'y passe est à
nous : sauvegarder etcd, renouveler les certificats, mettre à jour.

Un cluster **managé** retire ce plan de contrôle de vos machines. Sur EKS,
AKS et GKE, `kubectl get nodes` ne montre que les nœuds de travail ; le
serveur d'API est une adresse fournie par le cloud, etcd est sauvegardé et
répliqué par lui, et l'on ne voit aucun pod `kube-apiserver` dans
`kube-system`.

![Qui fait quoi : plan de contrôle, mises à jour, nœuds, réseau, LoadBalancer, stockage, identité et applications, pour le labo, EKS, AKS et GKE](cloud.svg)

Le cloud ne reprend pas tout au même degré. Le plan de contrôle lui
appartient entièrement ; les nœuds, les mises à jour et l'identité des pods
sont **partagés** : le cloud fournit le mécanisme, vous décidez quand et
comment. Les applications, et les outils autour (Argo CD, Prometheus,
Vault…), restent à vous partout.

## La démonstration

Le script [`demo.sh`](demo.sh) relève, dans le **labo complet**, ce que
l'on y gère soi-même ; il lit le plan de contrôle par `vagrant ssh`, sans
rien changer. Sortie complète : [`resultats.txt`](resultats.txt).

**Le plan de contrôle du labo** :

```text
== 1. Le plan de contrôle du labo
  NŒUD           VERSION
  controlplane   v1.37.3
  node01         v1.37.3
  node02         v1.37.3
  pods du plan de contrôle (kube-system, tier=control-plane) :
    etcd-controlplane                      controlplane
    kube-apiserver-controlplane            controlplane
    kube-controller-manager-controlplane   controlplane
    kube-scheduler-controlplane            controlplane
  manifestes statiques (/etc/kubernetes/manifests) :
    etcd.yaml
    kube-apiserver.yaml
    kube-controller-manager.yaml
    kube-scheduler.yaml
  données d'etcd : 597M
```

Quatre fichiers YAML sur un disque, et une base etcd de 597 Mo qui contient
tout le cluster : Deployments, Secrets, historique des releases Helm. Si ce
disque est perdu sans sauvegarde, le cluster l'est aussi. Le labo n'a qu'un
plan de contrôle ; en production, on en monte trois, pour qu'etcd garde
une majorité quand un nœud tombe. Sur un cloud managé, cette haute
disponibilité est incluse (EKS, GKE régional) ou fait partie de l'offre
payante (AKS Standard, avec un engagement de disponibilité).

**Les certificats** :

```text
== 2. Les certificats
  admin.conf   expire le Dec 05, 2027, dans 355d
  apiserver    expire le Dec 05, 2027, dans 355d
  etcd-server  expire le Dec 05, 2027, dans 355d
  ca           autorité, expire le Dec 02, 2036, dans 9y
  certificats valables un an : 11
```

kubeadm signe onze certificats pour un an. Ils sont renouvelés à chaque
`kubeadm upgrade` ; un cluster qu'on ne met jamais à jour cesse de
fonctionner au bout d'un an, quand le serveur d'API refuse ses propres
certificats. C'est une panne classique des clusters montés à la main. Sur
un cloud managé, ces certificats ne sont ni visibles ni à renouveler.

**La mise à jour** :

```text
== 3. La mise à jour
  COMPONENT   NODE           CURRENT   TARGET
  kubelet     controlplane   v1.37.3   v1.37.4
  kubelet     node01         v1.37.3   v1.37.4
  kubelet     node02         v1.37.3   v1.37.4

  COMPONENT                 NODE           CURRENT   TARGET
  kube-apiserver            controlplane   v1.37.3   v1.37.4
  kube-controller-manager   controlplane   v1.37.3   v1.37.4
  kube-scheduler            controlplane   v1.37.3   v1.37.4
  kube-proxy                               1.37.3    v1.37.4
  CoreDNS                                  v1.14.6   v1.14.6
  etcd                      controlplane   3.7.0-0   3.7.0-0
  à lancer : kubeadm upgrade apply v1.37.4
```

Une version corrective est sortie depuis l'installation du labo. Pour
l'appliquer : mettre à jour le paquet kubeadm, lancer `kubeadm upgrade
apply` sur le plan de contrôle, puis, nœud par nœud, vider le nœud
(`kubectl drain`), mettre à jour kubelet, le remettre en service. Kubernetes
sort trois versions mineures par an, chacune maintenue environ quatorze
mois : il faut monter d'une mineure au moins une fois par an, une à la
fois.

Sur un cloud managé, la même mise à jour est une commande ou un réglage :
`eksctl upgrade cluster` ou la console sur EKS, un **canal de mise à jour
automatique** sur AKS, des **canaux de version** (rapide, normal, stable)
sur GKE, qui mettent à jour seuls dans une fenêtre de maintenance. Le cloud
fait le travail ; il reste à vérifier, avant, que les manifestes n'utilisent
pas d'API retirée, et à accepter que les pods soient déplacés quand les
nœuds sont remplacés : un PodDisruptionBudget limite le nombre de copies
arrêtées à la fois.

**Les modules installés par le labo** :

```text
== 4. Les modules installés par le labo
  calico-system    11 pods  réseau des pods (CNI)
  metallb-system    4 pods  adresses LoadBalancer
  nfs-provisioner   1 pod   volumes persistants
  external-dns      1 pod   noms DNS
  kube-system       1 pod   métriques (kubectl top)
```

Kubernetes ne fournit ni réseau entre les pods, ni adresse externe, ni
disque : il définit des interfaces (CNI, `type: LoadBalancer`, CSI) et
laisse d'autres les implémenter. Dans le labo, k8s-provisioner a installé
Calico, MetalLB et un provisionneur NFS. Sur un cloud, ces trois-là sont
fournis par lui, branchés sur son réseau, ses répartiteurs de charge et
ses disques : c'est l'objet de la page suivante.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Sur la VM `controlplane`, lire `/etc/kubernetes/manifests/etcd.yaml` :
   où sont les données, et sur quel port etcd écoute-t-il ? Comment
   sauvegarder etcd (`etcdctl snapshot save`) ?
3. Dans la documentation d'EKS, d'AKS ou de GKE, trouver la durée de
   support d'une version mineure de Kubernetes, et ce qui arrive à un
   cluster resté sur une version qui n'est plus suivie.
