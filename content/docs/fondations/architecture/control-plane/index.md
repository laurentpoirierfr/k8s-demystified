---
title: "II.1.1 Le control plane : la capitainerie"
weight: 1
---

# II.1.1 Le control plane : la capitainerie

## Quatre composants, un seul guichet

Un cluster se partage en deux : le **control plane**, qui décide, et les
**nœuds**, qui exécutent. Le control plane du labo tourne sur le nœud
`k8s-demystified` ; dans un cluster de production, il est réparti sur trois
machines au moins, pour survivre à la perte de l'une d'elles.

![Le control plane et deux nœuds : kubectl, le planificateur, les contrôleurs et les kubelets s'adressent tous au serveur d'API, seul à lire et écrire dans etcd](architecture.svg)

| Composant | Rôle | Dans le port |
|---|---|---|
| `kube-apiserver` | le **serveur d'API** : la seule porte d'entrée. Il vérifie qui demande, valide la demande, l'enregistre | le guichet de la capitainerie |
| `etcd` | une base clé-valeur répartie, qui garde **tout l'état** du cluster | le registre du port |
| `kube-scheduler` | le **planificateur** : choisit un nœud pour chaque pod qui n'en a pas | le placier |
| `kube-controller-manager` | les **contrôleurs** : chacun exécute une boucle de réconciliation (ReplicaSets, nœuds, Services…) | les surveillants |

Le point essentiel est sur le schéma : **tout passe par le serveur d'API**.
`kubectl` ne parle qu'à lui ; le planificateur et les contrôleurs aussi ; les
kubelets des nœuds aussi. Et lui seul lit et écrit dans etcd. Les composants
ne s'appellent jamais entre eux : ils **observent** les ressources qui les
concernent, par le serveur d'API, et y écrivent leurs décisions.

## La démonstration

Le script [`demo.sh`](demo.sh) observe la capitainerie du labo (`make labo`).
Sortie complète : [`resultats.txt`](resultats.txt).

**Les composants**, et ce qui les lance :

```text
COMPOSANT                 NŒUD              ÉTAT
etcd                      k8s-demystified   Running
kube-apiserver            k8s-demystified   Running
kube-controller-manager   k8s-demystified   Running
kube-scheduler            k8s-demystified   Running

Ils sont lancés par le kubelet du nœud, depuis des fichiers (pods statiques) :
  etcd.yaml
  kube-controller-manager.yaml
  kube-apiserver.yaml
  kube-scheduler.yaml
```

Le control plane est fait de pods, comme la boutique. Mais ceux-là ne
peuvent pas être lancés par le serveur d'API, qui en fait partie : le kubelet
du nœud les lance directement depuis des fichiers posés dans
`/etc/kubernetes/manifests`. Ce sont des **pods statiques**. La page II.1.3
s'en servira pour arrêter un composant : il suffit d'en retirer le fichier.

**kubectl ne parle qu'au serveur d'API**, en HTTPS :

```text
$ kubectl get nodes -v=6
  GET /api/v1/nodes  →  200 OK
serveur d'API : https://192.168.67.2:8443
```

`kubectl get nodes` n'est qu'une requête `GET` sur une API REST. Tout ce que
fait `kubectl`, un autre programme peut le faire : c'est ce que font Helm,
Argo CD ou les contrôleurs eux-mêmes.

**Tout l'état est dans etcd** :

```text
etcd 3.7.0, 368 clés sous /registry
types les plus nombreux :
    78  clusterroles
    67  clusterrolebindings
    49  serviceaccounts
    34  events
    23  apiregistration.k8s.io
    13  rolebindings
    13  pods
    12  roles
```

Avant même la boutique, le labo contient 368 objets, surtout des règles de
droits d'accès (chapitre IV.4). Les 34 événements viennent des démonstrations
précédentes : Kubernetes les garde une heure. Leur nombre varie donc d'un
passage à l'autre ; celui des autres types, non. On crée ensuite la boutique, en deux copies :

```text
clés de l'espace de noms demo-architecture :
  /registry/configmaps/demo-architecture/kube-root-ca.crt
  /registry/deployments/demo-architecture/boutique
  /registry/events/demo-architecture/…   (11 clés)
  /registry/pods/demo-architecture/boutique-57d76847f4-xxxxx   (2 clés)
  /registry/replicasets/demo-architecture/boutique-57d76847f4
  /registry/serviceaccounts/demo-architecture/default

valeur du Deployment boutique dans etcd : 2018 octets, format :
  k   8   s  \0
  (« k8s » suivi d'un octet nul : le format binaire protobuf de Kubernetes)
```

Une seule commande a produit un Deployment, un ReplicaSet, deux pods et onze
événements : le Deployment, créé par `kubectl`, a fait créer le ReplicaSet par
son contrôleur, qui a fait créer les pods par le sien. Chaque objet est une
clé, sa valeur l'objet sérialisé.

> [!WARNING]
> etcd est la mémoire du cluster : le perdre, c'est perdre la description de
> tout ce qui tourne, et les Secrets avec. Il se sauvegarde (`etcdctl snapshot
> save`), et sa sauvegarde se protège comme les Secrets qu'elle contient. Un
> cluster géré par un cloud s'en charge pour vous.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Lancer `kubectl get pods -A -v=8` et chercher la ligne de la réponse : quel
   format a-t-elle ? Que change `-o json` ?
3. Lister les ressources que connaît le serveur d'API :
   `kubectl get --raw /api/v1 | python3 -m json.tool | grep '"name"' | head`.

La [page suivante](../noeuds/) monte à bord d'un navire.
