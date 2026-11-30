---
title: "II.2.1 Impératif ou déclaratif"
weight: 1
---

# II.2.1 Impératif ou déclaratif

## Le chauffage ou le thermostat

Il y a deux façons de chauffer une pièce. On peut allumer la chaudière, la
laisser tourner un moment, l'éteindre, revenir voir, recommencer : c'est
**impératif**, on donne des ordres. Ou l'on règle un thermostat sur 21 °C : c'est
**déclaratif**, on dit le résultat voulu, et le thermostat compare sans cesse la
température mesurée à la consigne pour corriger l'écart. Si quelqu'un ouvre
la fenêtre, il relance la chaudière ; personne n'a besoin de le lui dire.

![Le thermostat et Kubernetes : une consigne, une mesure, un écart, et une action qui le corrige, sans fin](thermostat.svg)

Kubernetes est un thermostat. La consigne, c'est la `spec` d'une ressource ;
la mesure, son `status` ; la chaudière, les contrôleurs du
[chapitre II.1](../../architecture/). Les commandes des chapitres précédents
(`kubectl run`, `create`, `scale`) ne faisaient que **modifier la consigne**,
une commande à la fois. Le modèle déclaratif écrit la consigne entière dans un
fichier, et l'envoie d'un coup : `kubectl apply -f boutique.yaml`.

## La démonstration

Le script [`demo.sh`](demo.sh) compare les deux façons, dans le labo. Sortie
complète : [`resultats.txt`](resultats.txt).

**Une commande impérative ne se rejoue pas** :

```text
$ kubectl create deployment boutique --image=…/boutique:0.1.0   (essai 1)
  deployment.apps/boutique created
$ kubectl create deployment boutique --image=…/boutique:0.1.0   (essai 2)
  refusé : deployments.apps "boutique" already exists
```

`create` dit « crée ». Si l'objet existe, l'ordre n'a plus de sens. Un script
d'installation fait de commandes ne marche donc qu'une fois, sur un cluster
vide, et dans le bon ordre.

**Un fichier se rejoue** :

```text
$ kubectl apply -f boutique.yaml   (essai 1)
  namespace/boutique created
  deployment.apps/postgres created
  service/postgres created
  deployment.apps/boutique created
  service/boutique created
$ kubectl apply -f boutique.yaml   (essai 2)
  namespace/boutique unchanged
  deployment.apps/postgres unchanged
  service/postgres unchanged
  deployment.apps/boutique unchanged
  service/boutique unchanged
```

`apply` dit « fais que ce soit ainsi ». La seconde fois, c'est déjà ainsi :
rien ne change. L'opération est **idempotente** : la rejouer est sans danger.

**Quel que soit l'état de départ** : on supprime le Service de la base et on
passe la boutique à 4 copies, à la main, puis on rejoue le fichier.

```text
à la main : Service postgres supprimé, boutique passée à 4 copies
$ kubectl apply -f boutique.yaml
  namespace/boutique unchanged
  deployment.apps/postgres unchanged
  service/postgres created
  deployment.apps/boutique configured
  service/boutique unchanged
copies de la boutique demandées : 2
Service postgres : service/postgres
```

`apply` a comparé chaque objet au fichier : il a recréé le Service manquant
(`created`), ramené la boutique à 2 copies (`configured`), et laissé le reste
tel quel. On ne dit pas comment aller de l'état actuel à l'état voulu ; on
dit l'état voulu, et Kubernetes calcule le chemin.

## Ce que le fichier change

| | Commandes | Fichier |
|---|---|---|
| Rejouer | ❌ `create` échoue si l'objet existe | ✅ `apply` est idempotent |
| Dépend de l'état de départ | ❌ oui, et de l'ordre des commandes | ✅ non |
| Dit ce qui est installé | ❌ il faut interroger le cluster | ✅ il suffit de lire le fichier |
| Relu, versionné, comparé | ❌ l'historique du terminal | ✅ git : revue, historique, retour arrière |
| Reproduire en recette, puis en production | ❌ rejouer les mêmes commandes, à la main | ✅ le même fichier, sur un autre cluster |

Les commandes impératives gardent leur place pour explorer, dépanner, ou
dans une démonstration. Mais tout ce qui doit durer passe par des fichiers.
C'est ce qui rendra possibles Helm, Helmfile et le GitOps de la partie V : le
fichier devient la seule source de vérité.

> [!TIP]
> Pour écrire un premier manifeste sans tout taper, `kubectl create … --dry-run=client
> -o yaml` affiche ce que la commande créerait, sans rien créer :
> `kubectl create deployment boutique --image=… --dry-run=client -o yaml > boutique.yaml`.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Appliquer [`boutique.yaml`](../manifeste/boutique.yaml), puis supprimer le
   Deployment `postgres` à la main. Que fait la boutique ? Que répond
   `kubectl apply -f boutique.yaml` ensuite ?
3. Générer le manifeste d'un Service avec `kubectl create service clusterip
   essai --tcp=80:8080 --dry-run=client -o yaml`. Que manque-t-il, par rapport
   au Service `boutique` du fichier ?

La [page suivante](../manifeste/) détaille ce que contient un manifeste.
