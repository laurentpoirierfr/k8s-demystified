---
title: "E.2 La console web"
weight: 2
---

# E.2 La console web

## Une console servie par le serveur d'API

La console de rusternetes n'est pas un déploiement à part, comme le
tableau de bord de Kubernetes ou l'interface d'Argo CD : le même processus
sert l'API et la console, sur le même port. La console est une application
web (React) qui ne lit que l'API standard de Kubernetes : `/api/v1/pods`,
les watch, les métriques. Elle montre donc ce que n'importe quel client
pourrait voir.

![Le poste joint la VM sur une seule adresse ; le processus rusternetes sert l'API et la console, garde son état dans SQLite, et fait créer les conteneurs des pods par Docker](vm.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique, lui envoie quelques
requêtes, puis capture huit vues de la console avec Chrome sans interface
([`captures.sh`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/labo/rusternetes/captures.sh)).
Firefox capture trop tôt, avant que la console ait lu l'API. Sortie
complète : [`resultats.txt`](resultats.txt). La console n'a qu'un thème,
sombre.

```text
== 1. Ce que montre la console
  pods : 4, Services : 4, types d'objets : 71
```

**Overview** : les pods en marche, les nœuds prêts, les Deployments et les
derniers événements.

![Vue Overview de la console : anneaux des pods, des nœuds et des Deployments, événements récents](console-overview.png)

**Topology** : le nœud, ses pods (un carré chacun) et les Services, avec
les liaisons entre eux.

![Vue Topology : le nœud node-1 et ses pods, les Services boutique, postgres, kubernetes et kube-dns](console-topology.png)

**Workloads** : les Deployments de la boutique et de PostgreSQL, leur
déploiement, et les pods.

![Vue Workloads : Deployments boutique (2/2) et postgres (1/1), tableau des pods](console-workloads.png)

**Networking** : les plages d'adresses, le DNS du cluster, et, pour chaque
Service, les pods vers lesquels il envoie.

![Vue Networking : plages d'adresses, DNS, routage des Services vers les pods](console-networking.png)

**Storage** : la StorageClass `standard`, la demande de volume de
PostgreSQL et le volume qui lui est lié.

![Vue Storage : StorageClass standard, PVC postgres liée à son PV](console-storage.png)

**Nodes** : le nœud unique, sa version, sa consommation de processeur et
de mémoire.

![Vue Nodes : node-1, prêt, avec ses jauges de processeur et de mémoire](console-nodes.png)

**Events** : les événements du cluster, filtrables par type et par raison.

![Vue Events : histogramme des événements et liste des derniers](console-events.png)

**Explore** : tous les types d'objets que l'API annonce, rangés par groupe.

![Vue Explore : les types d'objets de l'API, par catégorie](console-explore.png)

```text
== 2. Les captures
  console-overview.png
  console-topology.png
  console-workloads.png
  console-networking.png
  console-storage.png
  console-nodes.png
  console-events.png
  console-explore.png
```

Rien dans ces vues n'est propre à rusternetes : pods, Deployments,
Services, volumes, événements sont des objets de l'API. La même console,
pointée vers un autre cluster (elle sait en gérer plusieurs, « Fleet »),
montrerait le même genre de vues ; c'est l'intérêt d'un contrat commun.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ouvrir la console, et changer le nombre de copies de la boutique depuis
   la vue Workloads. Que voit `kubectl get deploy -n boutique -w` ?
3. Dans les outils de développement du navigateur, onglet réseau : quelles
   adresses de l'API la console appelle-t-elle ?
