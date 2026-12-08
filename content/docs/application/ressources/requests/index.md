---
title: "III.5.1 Réserver : les requests"
weight: 1
---

# III.5.1 Réserver : les requests

## Une réservation, pas une consommation

Quand le planificateur (*scheduler*) cherche un nœud pour un pod, il ne
regarde pas ce que les nœuds **consomment** : la consommation change à chaque
seconde. Il regarde ce qu'ils ont **promis**. Chaque conteneur déclare une
**request** : la part de processeur et de mémoire qu'il lui faut. Le
planificateur ne place le pod que sur un nœud où la somme des requests déjà
promises, plus la sienne, tient dans ce que le nœud **offre** (*allocatable* :
sa capacité, moins ce que gardent le système et le kubelet).

La boutique du chapitre ([`boutique.yaml`](../boutique.yaml)) réserve :

```yaml
          resources:
            requests:             # réservé : le planificateur en tient compte
              cpu: 100m           # un dixième de processeur
              memory: 64Mi
```

Les unités :

- **processeur** : en millièmes de processeur, les *millicores*. `100m` est
  un dixième de processeur, `1` (ou `1000m`) un processeur entier, c'est-à-dire
  un cœur, ou un processeur virtuel d'une VM ;
- **mémoire** : en octets, avec les suffixes binaires `Ki`, `Mi`, `Gi`
  (1 Mi = 1 048 576 octets). `M`, sans `i`, compte en puissances de 10 :
  `128M` vaut un peu moins que `128Mi`.

Une request est une **garantie** : le nœud qui accepte le pod s'engage à lui
laisser au moins cette part. Ce n'est **pas un plafond** : rien n'empêche la
copie de consommer davantage si le nœud a de la marge. Le plafond, c'est la
limit, à la [page suivante](../limits/).

## La démonstration

Le script [`demo.sh`](demo.sh) regarde ce que les nœuds du **labo complet**
offrent et ont déjà promis, y installe la boutique, puis lui fait demander
plus que le cluster ne peut promettre. Sortie complète :
[`resultats.txt`](resultats.txt).

**Ce que les nœuds offrent** :

```text
== 1. Ce que les nœuds offrent, et ce qui est déjà réservé (requests)
  NOEUD         OFFERT      PROCESSEUR    MEMOIRE
  controlplane  4c 9.6Gi    2380m (59%)   2854Mi (28%)
  node01        2c 5.7Gi    1580m (79%)   2944Mi (50%)
  node02        2c 3.7Gi    950m (47%)    1204Mi (31%)
```

`kubectl describe node` donne, sous `Allocated resources`, la somme des
requests des pods du nœud, et le pourcentage de ce qu'il offre. Le labo a
déjà ses locataires : Prometheus, Grafana, Istio, Calico… `node01` a promis
les trois quarts de son processeur avant même que la boutique n'arrive.

**La boutique au repos** :

```text
== 2. La boutique : 2 copies, 100m et 64Mi réservés chacune
  POD                         QOS         NOEUD
  boutique-7b9f5768c5-drqx6   Burstable   node01
  boutique-7b9f5768c5-kxjwh   Burstable   controlplane
  postgres : QoS BestEffort (aucune request, aucune limit)
  consommation au repos (kubectl top) :
    boutique-7b9f5768c5-drqx6 : processeur 1m, mémoire 6Mi
    boutique-7b9f5768c5-kxjwh : processeur 1m, mémoire 6Mi
```

Chaque copie a réservé 100m, et en consomme **1m** : un centième de sa
réservation. Les 99m restants ne servent à personne d'autre : le planificateur
les compte comme pris. Une request trop haute **gaspille** le cluster ; une
request trop basse entasse les pods sur un nœud qui ne pourra pas tenir ses
promesses quand ils travailleront tous en même temps.

**Une copie qui demande 4 processeurs** :

```text
== 3. Une copie qui demande 4 processeurs
  gourmande : Pending
    0/3 nodes are available: 3 Insufficient cpu. preemption: 0/3 nodes are
    available: 1 No preemption victims found for incoming pod, 2 Preemption
    is not helpful for scheduling.
```

Aucun nœud n'a 4 processeurs libres : le pod reste **`Pending`**, aussi
longtemps qu'il le faudra, et l'événement `FailedScheduling` dit pourquoi.
Ce n'est pas une erreur, c'est une attente : qu'un nœud se libère, ou que le
cluster grandisse (chez un fournisseur de cloud, un *cluster autoscaler*
ajoute alors un nœud).

**20 copies de 500m, qui ne font rien** :

```text
== 4. 20 copies qui réservent 500m chacune, sans rien faire
  Pending : 15
  Running : 5
  copies placées, par nœud :
    controlplane : 3
    node02 : 2
  NOEUD         OFFERT      PROCESSEUR    MEMOIRE
  controlplane  4c 9.6Gi    3780m (94%)   2950Mi (29%)
  node01        2c 5.7Gi    1580m (79%)   2944Mi (50%)
  node02        2c 3.7Gi    1950m (97%)   1332Mi (34%)
```

Chaque copie consomme 1m, mais en **réserve** 500m. Le planificateur en
place 3 sur `controlplane`, 2 sur `node02`, aucune sur `node01` (il ne lui
reste que 420m) : 5 copies, et **15 en attente**, sur un cluster dont les
processeurs sont pourtant presque au repos. (`controlplane` passe de 2380m à
3780m réservés, et non 3880m : les autres pods du labo vont et viennent, et
leurs réservations avec eux.)

![Le planificateur range les copies d'après leurs requests : 3 sur controlplane, 0 sur node01, 2 sur node02, 15 en attente](requests.svg)

## Choisir une request

Une request se règle sur la consommation **habituelle**, mesurée, et non sur
le pire cas ni sur une valeur au hasard. `kubectl top`, qui lit
**metrics-server**, en donne un instantané ; Prometheus (chapitre IV.3), son
histoire. Et un pod **sans** request ne réserve rien : il passe partout, mais
n'a aucune garantie, comme PostgreSQL ici (`BestEffort`) ; la page suivante
dira ce que cela lui coûte.

> [!NOTE]
> Une équipe peut aussi se voir imposer des valeurs : un **LimitRange** donne
> des requests et des limits par défaut aux conteneurs d'un espace de noms qui
> n'en déclarent pas, et un **ResourceQuota** plafonne la somme des requests
> de tout l'espace de noms. Le chapitre IV.4 les reprendra, avec les droits
> des équipes.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Remplacer la request de 500m par 400m dans l'étape 4. Combien de copies
   trouvent une place, et où ?
3. Demander `memory: 8Gi`, sans request de processeur. Que dit l'événement
   `FailedScheduling` ?
