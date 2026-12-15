---
title: "D.2 Les ressources et les sondes"
weight: 2
---

# D.2 Les ressources et les sondes

Le script [`demo.sh`](demo.sh) crée quatre pods,
[`pods.yaml`](pods.yaml), chacun tombé dans un piège, dans le **labo
complet**. Sortie complète : [`resultats.txt`](resultats.txt).

## « Sans requests, le pod prend ce qu'il faut »

```text
== 1. Sans requests
$ kubectl get pod sans-requests -n pieges -o \
    jsonpath='{.status.qosClass}' ; echo
BestEffort
```

Sans requests ni limits, le pod est en classe **BestEffort** : le
planificateur le place sans rien réserver pour lui, et, quand le nœud
manque de mémoire, il est **expulsé le premier**. Un pod qui ne demande
rien n'a droit à rien.

**À faire** : des requests sur chaque conteneur, mesurées (chapitre
[III.5](../../../application/ressources/)) ; un LimitRange met des valeurs
par défaut dans un espace de noms (chapitre
[IV.4](../../../exploitation/securite/)).

## « Un pod trop gros attend qu'une place se libère »

```text
== 2. Des requests trop grandes
$ kubectl get pod gourmand -n pieges
NAME       READY   STATUS    RESTARTS   AGE
gourmand   0/1     Pending   0          1s
$ kubectl get events -n pieges --field-selector \
    involvedObject.name=gourmand -o jsonpath='{.items[0].message}' ; echo
0/3 nodes are available: 3 Insufficient cpu. preemption: 0/3 nodes are
available: 3 Preemption is not helpful for scheduling.
```

Le planificateur place selon les **requests**, pas selon la consommation
réelle : 64 processeurs demandés, aucun nœud ne les a, et le pod reste
`Pending`. Il le restera : aucune place ne se libérera assez. Sans
autoscaler de cluster (sur un cloud), rien ne change, et rien ne prévient,
sauf cet événement.

**À faire** : regarder les événements d'un pod `Pending`
(`kubectl describe pod`) ; la raison y est écrite.

## « Une limit de mémoire ralentit le conteneur »

```text
== 3. Une limit de mémoire dépassée
$ kubectl get pod fuite -n pieges -o \
    jsonpath='{.status.containerStatuses[0].lastState.terminated.reason} \
    {.status.containerStatuses[0].lastState.terminated.exitCode}' ; echo
Error 137
```

Une limit de processeur **ralentit** ; une limit de mémoire **tue**. Le
conteneur `fuite` grossit jusqu'à 32 Mi, et le noyau le tue : `OOMKilled`,
code 137 (128 + 9, le signal `SIGKILL`). Kubernetes le relance, il
grossit, il est tué : `CrashLoopBackOff`.

**À faire** : une limit de mémoire au-dessus de ce que l'application
consomme vraiment, mesurée (`kubectl top`) ; regarder `lastState` d'un pod
qui redémarre (chapitre [IV.2](../../../exploitation/debug/)).

## « La sonde liveness protège l'application »

Le pod `lent` met 20 s à démarrer son serveur ; sa sonde liveness le juge
mort après 6 s sans réponse.

```text
== 4. Une sonde liveness trop pressée
$ kubectl get pod lent -n pieges
NAME   READY   STATUS             RESTARTS     AGE
lent   0/1     CrashLoopBackOff   2 (0s ago)   25s
$ kubectl get events -n pieges --field-selector involvedObject.name=lent \
    --sort-by=.firstTimestamp -o custom-columns=RAISON:.reason,FOIS:.count
RAISON      FOIS
Scheduled   <none>
Pulled      3
Created     3
Started     3
Unhealthy   9
Killing     3
BackOff     2
$ kubectl get events -n pieges --field-selector \
    involvedObject.name=lent,reason=Killing -o jsonpath='{.items[0].message}' \
    ; echo
Container c failed liveness probe, will be restarted
```

Tué avant d'avoir pu répondre, relancé, tué encore : l'application ne
démarre **jamais**, et `CrashLoopBackOff` espace les essais. Une sonde
liveness mal réglée fait plus de dégâts que pas de sonde du tout.

**À faire** : une sonde **startup** pour couvrir le démarrage, une
liveness qui ne vérifie que le processus lui-même (jamais la base de
données), et des seuils larges (chapitre
[III.4](../../../application/sondes/)).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter au pod `lent` une sonde startup qui laisse 30 s. Combien de
   redémarrages, cette fois ?
3. Donner au pod `fuite` une limit de mémoire de 1 Gi. Que devient-il, et
   que devient le nœud ?
