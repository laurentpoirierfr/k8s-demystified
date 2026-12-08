---
title: "III.5.2 Plafonner : les limits"
weight: 2
---

# III.5.2 Plafonner : les limits

## Un plafond, imposé par le noyau

La request réserve ; elle n'empêche rien. Une copie qui réserve 100m peut en
consommer 2 000m, si le nœud les a. La **limit** est le plafond. Ce n'est pas
le kubelet qui la fait respecter, mais le **noyau Linux** du nœud, par les
groupes de contrôle (*cgroups*) dans lesquels tourne chaque conteneur.

```yaml
          resources:
            requests:             # réservé : le planificateur en tient compte
              cpu: 100m           # un dixième de processeur
              memory: 64Mi
            limits:               # plafond : le noyau l'impose
              cpu: "1"
              memory: 128Mi
```

Les deux ressources ne se plafonnent pas de la même façon :

- le **processeur** se partage dans le temps. Le noyau accorde au conteneur
  une part de chaque période de 100 ms : avec une limite de 100m, 10 ms de
  calcul, puis il le fait **attendre** la période suivante. Le conteneur est
  **ralenti**, jamais arrêté ;
- la **mémoire** ne se reprend pas : un octet donné ne peut pas être prêté
  « un peu moins ». Au-delà de la limite, le noyau **tue** le processus.

![Le processeur limité à 100m calcule 10 ms par période de 100 ms et attend le reste ; la mémoire limitée à 128 Mi est tuée au premier dépassement](limites.svg)

## La démonstration

La boutique 0.4.0 offre deux routes de démonstration, ouvertes par
`PANNES_SIMULEES=oui` : `GET /calcul?n=…` fait un travail fixe (`n` tours de
SHA-256) et dit combien de temps il a pris ; `POST /memoire?mo=…` retient
`mo` Mi de plus, jusqu'à l'arrêt du processus.

Le script [`demo.sh`](demo.sh) installe une copie de la boutique dans le
**labo complet**, et l'appelle depuis le pod `client`. Sortie complète :
[`resultats.txt`](resultats.txt).

**Le processeur** : le même calcul, sous trois limites.

```text
== A. Processeur : GET /calcul?n=1000000, trois appels par limite
  limite 1     : 269 ms 246 ms 312 ms
  limite 200m  : 1411 ms 1537 ms 1602 ms
  limite 100m  : 3691 ms 2598 ms 2500 ms
  la copie a-t-elle redémarré ? 0 redémarrage
```

Le travail ne change pas ; seul le temps change. Sous une limite de 1, le
calcul prend 250 à 310 ms ; à 200m, cinq à six fois plus ; à 100m, environ
dix fois plus (de 2 500 à 3 700 ms selon l'appel et le passage). Le conteneur n'est jamais arrêté : il est **étranglé**
(*throttled*). Pour le client, c'est une boutique lente, sans erreur, sans
redémarrage, et sans rien dans les journaux : la panne la plus discrète qui
soit. Elle se lit dans les métriques du nœud
(`container_cpu_cfs_throttled_periods_total`, que le chapitre IV.3 mettra
sous Prometheus).

**La mémoire** : 30 Mi de plus à chaque appel, sous une limite de 128 Mi.

```text
== B. Mémoire : limite de 128Mi, 30 Mi de plus à chaque appel
  appel 1 : {"pod":"boutique-7b9f5768c5-2s7lr","retenu_mo":30}
  appel 2 : {"pod":"boutique-7b9f5768c5-2s7lr","retenu_mo":60}
  appel 3 : {"pod":"boutique-7b9f5768c5-2s7lr","retenu_mo":90}
  appel 4 : {"pod":"boutique-7b9f5768c5-2s7lr","retenu_mo":120}
  appel 5 : (pas de réponse)
  boutique-7b9f5768c5-2s7lr : 1 redémarrage, arrêt : OOMKilled, code 137
  après le redémarrage : {"pod":"boutique-7b9f5768c5-2s7lr","retenu_mo":30}
```

Jusqu'à 120 Mi, tout va bien. Au cinquième appel, la boutique dépasse
128 Mi : le noyau la **tue** (*OOM kill*, de *out of memory*). Le kubelet
note la raison, `OOMKilled`, et le code de sortie, **137** : 128 + 9, le
signal `SIGKILL`, qu'un processus ne peut ni intercepter ni retarder. Pas
d'arrêt propre, pas de délai de grâce : la requête en cours est perdue. Puis
le kubelet relance le conteneur, dans le même pod, et la mémoire repart de
zéro.

> [!TIP]
> Un conteneur qui redémarre avec le code 137 a reçu `SIGKILL`. Si la raison
> est `OOMKilled`, il a dépassé sa limite de mémoire : augmenter la limite,
> ou chercher la fuite. `kubectl describe pod` montre les deux dans `Last
> State`.

## Les classes de QoS

D'après ses requests et ses limits, Kubernetes range chaque pod dans une
**classe de qualité de service** (QoS) :

```text
== C. Les classes de QoS
  requests 100m/64Mi, limits 1/128Mi : Burstable
  requests = limits (200m/128Mi)     : Guaranteed
  postgres, ni requests ni limits     : BestEffort
```

| Classe | Condition | Si le nœud manque de mémoire |
|---|---|---|
| `Guaranteed` | requests = limits, pour le processeur et la mémoire de chaque conteneur | expulsé en dernier |
| `Burstable` | au moins une request ou une limit, sans être `Guaranteed` | expulsé selon son dépassement de la request |
| `BestEffort` | ni request ni limit | **expulsé en premier** |

La classe compte quand le **nœud** manque de mémoire, pas un conteneur : le
kubelet expulse alors des pods (*eviction*) pour se protéger, en commençant
par les `BestEffort`. Or PostgreSQL, dans la configuration du chapitre III.2,
n'a ni request ni limit : c'est le premier pod que le nœud sacrifierait.
Pour une base de données, c'est exactement le mauvais choix.

## Quelles limites poser ?

- **Mémoire** : toujours une limite, et de préférence **égale à la
  request**. Une copie qui consomme plus qu'elle n'a réservé vit sur la
  mémoire des autres ; le jour où le nœud la réclame, c'est elle qu'on tue.
- **Processeur** : toujours une request. La limite est discutée : elle
  protège les voisins, mais étrangle la copie même quand le nœud a du
  processeur libre, et la démonstration montre ce que cela coûte. Beaucoup
  d'équipes ne posent qu'une request de processeur, et surveillent
  l'étranglement.
- **Mesurer avant de choisir** : `kubectl top`, puis Prometheus (IV.3). Le
  Vertical Pod Autoscaler, installé dans le labo, peut aussi recommander des
  valeurs d'après la consommation observée.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Appeler `GET /calcul?n=1000000` sous une limite de 100m, avec
   `curl --max-time 2`. Que voit le client ? Que dit `kubectl get pod` ?
3. Donner à PostgreSQL une request et une limit égales (`250m`, `256Mi`).
   Quelle est sa classe de QoS ?
