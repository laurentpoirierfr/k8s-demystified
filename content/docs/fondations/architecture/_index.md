---
title: "II.1 L'architecture d'un cluster"
bookCollapseSection: true
weight: 1
---

# Chapitre II.1 — L'architecture d'un cluster

Le [chapitre I.3](../../pourquoi/orchestration/) a montré ce que fait
Kubernetes. Celui-ci ouvre le capot : de quelles pièces est fait un cluster,
qui fait quoi, et ce qui se passe quand l'une d'elles manque. Dans l'image du
port, c'est la visite de la capitainerie, puis d'un navire.

## Le fil rouge : qui a lancé la boutique ?

Au chapitre I.3, une commande a fait apparaître trois copies de la boutique
sur deux nœuds. Entre la commande et les conteneurs qui tournent, plusieurs
composants se sont passé le relais. Les connaître, c'est savoir où chercher
quand quelque chose ne marche pas.

| Situation | Ce qui se passe, et pourquoi |
|---|---|
| Un pod reste `Pending`, sans nœud | personne ne l'a placé : le planificateur est arrêté, ou aucun nœud ne convient |
| Un nœud passe `NotReady` | son kubelet ne donne plus de nouvelles ; ses conteneurs, eux, tournent peut-être encore |
| `kubectl` répond « connection refused » | le serveur d'API est injoignable ; les applications, elles, servent toujours |

Résultats clés des démonstrations, dans le labo :

| Mesure | Résultat |
|---|---|
| Composants du control plane | 4 pods statiques sur le nœud `k8s-demystified` : serveur d'API, etcd, planificateur, gestionnaire de contrôleurs |
| État du cluster dans etcd | 368 clés sous `/registry`, en protobuf |
| Battement de cœur d'un nœud | bail renouvelé toutes les 10 s |
| Création d'un pod | placé avant 95 ms, conteneur en marche à 605 ms |
| Sans planificateur | pod `Pending` sans nœud pendant 20 s ; placé 1,9 s après son retour |
| Sans kubelet | nœud `NotReady` au bout de 53 s ; le conteneur répond toujours |
| Sans serveur d'API | `kubectl` refusé ; la boutique répond toujours |

## Plan du chapitre

1. [Le control plane : la capitainerie](control-plane/) : serveur d'API,
   etcd, planificateur et contrôleurs, observés dans le labo.
2. [Les nœuds : les navires](noeuds/) : kubelet, containerd, kube-proxy,
   et ce qu'un nœud annonce de lui-même.
3. [Le parcours d'un pod](parcours/) : de `kubectl run` au conteneur qui
   tourne, et ce qui reste debout quand une pièce manque.
