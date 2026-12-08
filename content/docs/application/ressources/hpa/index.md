---
title: "III.5.3 Grandir avec la charge : l'HPA"
weight: 3
---

# III.5.3 Grandir avec la charge : l'HPA

## Un thermostat pour le nombre de copies

Jusqu'ici, la boutique tournait sur un nombre fixe de copies, écrit dans son
Deployment. Le soir des soldes, deux copies ne suffisent plus ; la nuit, deux
copies attendent pour rien. Le **HorizontalPodAutoscaler** (HPA) règle le
nombre de copies comme un thermostat règle le chauffage : il mesure, compare
à une cible, et ajuste. [`hpa.yaml`](hpa.yaml) :

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: boutique
  namespace: boutique
spec:
  scaleTargetRef:                 # ce qu'il fait grandir
    apiVersion: apps/v1
    kind: Deployment
    name: boutique
  minReplicas: 2
  maxReplicas: 10
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization       # en pourcentage de la request
          averageUtilization: 50  # 50 % de 100m : 50m par copie, en moyenne
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 60   # 300 s par défaut ; raccourci ici
```

Toutes les 15 s, le contrôleur de l'HPA lit la consommation de processeur
des copies (par **metrics-server**, comme `kubectl top`), la rapporte à leur
**request**, et en fait la moyenne. Puis il calcule :

```
copies voulues = arrondi supérieur (copies × utilisation / cible)
```

Avec 2 copies à 150 % pour une cible de 50 %, il en veut 6. L'utilisation se
mesure **en pourcentage de la request** : sans request de processeur, l'HPA
ne peut rien calculer. C'est une raison de plus d'en poser une
([page III.5.1](../requests/)).

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique et l'HPA dans le **labo
complet**. Puis trois clients ([`charge.yaml`](charge.yaml)) appellent
`GET /calcul` sans arrêt, pendant 4 minutes, et s'arrêtent. Sortie complète :
[`resultats.txt`](resultats.txt).

**La charge monte** :

```text
== 3 clients appellent GET /calcul sans arrêt
  +  0 s  processeur    1 %  copies voulues  2, prêtes  2
  + 16 s  processeur    1 %  copies voulues  2, prêtes  2
  + 31 s  processeur  264 %  copies voulues  6, prêtes  2
  + 46 s  processeur  293 %  copies voulues 10, prêtes  6
  + 61 s  processeur  208 %  copies voulues 10, prêtes 10
  + 76 s  processeur   77 %  copies voulues 10, prêtes 10
  …
  +228 s  processeur   64 %  copies voulues 10, prêtes 10
```

Il faut 31 s pour que la charge se voie : metrics-server mesure par fenêtres,
et l'HPA ne regarde que toutes les 15 s. Puis tout va vite. À 264 %, la
formule demande 11 copies ; l'HPA n'en ajoute que 4, à 6 (il ne fait pas plus
que doubler, ou ajouter 4 copies, en 15 s), puis passe à 10 au tour suivant.
À +61 s, les 10 copies sont prêtes, et l'utilisation retombe.

Elle se stabilise autour de **63 %**, au-dessus de la cible de 50 % : la
formule voudrait 13 copies, mais `maxReplicas` en autorise 10. Le plafond
protège le cluster (et la facture) d'une boucle qui ne s'arrête pas ; il
doit être fixé d'après ce que les nœuds peuvent porter, puisque chaque copie
réserve 100m.

**La charge s'arrête** :

```text
== Les clients s'arrêtent
  +  0 s  processeur   66 %  copies voulues 10, prêtes 10
  + 16 s  processeur   60 %  copies voulues 10, prêtes 10
  + 31 s  processeur   66 %  copies voulues 10, prêtes 10
  + 46 s  processeur   64 %  copies voulues 10, prêtes 10
  + 61 s  processeur   10 %  copies voulues 10, prêtes 10
  + 76 s  processeur    1 %  copies voulues 10, prêtes 10
  + 91 s  processeur    1 %  copies voulues 10, prêtes 10
  +107 s  processeur    1 %  copies voulues  2, prêtes  2
  +122 s  processeur    1 %  copies voulues  2, prêtes  2
  +137 s  processeur    1 %  copies voulues  2, prêtes  2
  +152 s  processeur    1 %  copies voulues  2, prêtes  2
  +167 s  processeur    1 %  copies voulues  2, prêtes  2
```

Les clients arrêtés, l'utilisation reste haute pendant près d'une minute :
metrics-server mesure sur une fenêtre glissante, qui contient encore la
charge. Elle tombe à 1 % vers +76 s. L'HPA attend alors la fin de sa
**fenêtre de stabilisation** (60 s ici), et revient d'un coup à 2 copies, son
minimum, à +107 s. Ses décisions, dans les événements :

```text
les décisions de l'HPA (événements) :
  - New size: 6; reason: cpu resource utilization (percentage of request)
    above target
  - New size: 10; reason: cpu resource utilization (percentage of request)
    above target
  - New size: 2; reason: All metrics below target
```

![Sous la charge de trois clients, l'HPA passe de 2 à 6 puis 10 copies en une minute ; l'utilisation retombe vers 63 %, au-dessus de la cible, au maximum de 10 copies ; les clients arrêtés, les copies reviennent à 2 environ deux minutes plus tard](hpa.svg)

## Monter vite, descendre lentement

L'HPA n'est pas symétrique, et c'est voulu :

- **à la montée**, il agit dès la mesure suivante, mais par paliers : par
  défaut, au plus le double des copies, ou 4 de plus, toutes les 15 s. Une
  boutique qui sature perd des clients : mieux vaut trop de copies un instant
  que pas assez ;
- **à la descente**, il attend : il retient la plus haute recommandation des
  5 dernières minutes (la *fenêtre de stabilisation*, ici raccourcie à 60 s).
  Une charge qui fluctue ne fait pas naître et mourir des copies sans cesse.

Le réglage `behavior` change ces deux comportements, par des politiques
(`policies`) et des fenêtres ; les valeurs par défaut conviennent le plus
souvent.

> [!WARNING]
> L'HPA ajoute des **pods**, pas des **nœuds**. Si les nouvelles copies ne
> trouvent pas de place, elles restent `Pending`, comme à la page III.5.1, et
> la boutique ne grandit pas. Chez un fournisseur de cloud, un *cluster
> autoscaler* (ou Karpenter) ajoute alors des nœuds ; dans le labo, le
> cluster a la taille de ses quatre VM.

## Au-delà du processeur

Le processeur est un indice commode, pas toujours le bon. Une boutique qui
attend sa base consomme peu de processeur et répond pourtant lentement. L'HPA
sait suivre aussi la mémoire, ou des **métriques de l'application** (requêtes
par seconde, longueur d'une file de messages), à condition qu'un adaptateur
les lui serve. **KEDA**, installé dans le labo, en fait son métier : il
fait grandir un Deployment d'après une file, un sujet Kafka, une requête
Prometheus, et sait même le ramener à **zéro** copie, ce que l'HPA seul ne
fait pas.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Passer `maxReplicas` à 20 et relancer. À combien de copies l'HPA
   s'arrête-t-il, et quelle utilisation moyenne affiche-t-il alors ?
3. Retirer la request de processeur de la boutique. Que dit `kubectl
   describe hpa boutique` ?

## Ce qu'il faut retenir du chapitre

- **La request réserve, la limit plafonne.** Le planificateur place les pods
  d'après leurs requests, jamais d'après leur consommation ; le noyau fait
  respecter les limits (III.5.1, III.5.2).
- **Une request gaspille ou entasse** : 20 copies qui consomment 1m mais
  réservent 500m n'ont trouvé que 5 places ; les 15 autres sont restées
  `Pending` sur un cluster au repos.
- **Le processeur limité ralentit, la mémoire limitée tue** : le même calcul
  a pris dix fois plus de temps sous 100m, sans erreur ni redémarrage ; au
  premier dépassement de 128 Mi, la boutique a été tuée (`OOMKilled`, 137).
- **Les classes de QoS décident qui part en premier** quand un nœud manque de
  mémoire : `BestEffort` d'abord. Une base de données sans request ni limit
  est la première sacrifiée.
- **L'HPA ajuste le nombre de copies** d'après l'utilisation, rapportée à la
  request : il monte vite, par paliers, et descend après une fenêtre de
  stabilisation. Il ajoute des pods, pas des nœuds (III.5.3).

Le chapitre III.6 regarde de près les fichiers d'un conteneur : ses couches,
ses volumes, et leurs droits.
