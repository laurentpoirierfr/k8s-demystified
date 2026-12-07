---
title: "III.4.2 Un démarrage lent : la sonde startup"
weight: 2
---

# III.4.2 Un démarrage lent : la sonde startup

## Le piège du démarrage

Certaines applications mettent du temps à démarrer : un cache à charger, des
migrations de schéma, une JVM qui chauffe. Pendant ce temps, `/healthz`
répond 503 : le processus n'est pas encore en état de servir. La boutique le
simule avec la variable `DEMARRAGE_LENT` : avec `60s`, elle attend une minute
après avoir rejoint sa base.

Or la sonde liveness de la page précédente perd patience après **trois
échecs, toutes les 5 s**. Elle ne distingue pas un conteneur qui démarre d'un
conteneur bloqué : pour elle, les deux ne répondent pas.

La réponse ancienne était `initialDelaySeconds` : attendre, disons, 90 s avant
la première sonde. Mais ce délai vaut pour **chaque** démarrage, même rapide,
et pendant ces 90 s, une copie bloquée n'est pas détectée. La réponse actuelle
est une troisième sonde, la **startup** :

```yaml
          startupProbe:           # démarré ? tant qu'elle échoue, rien d'autre
            httpGet:
              path: /healthz
              port: 8080
            periodSeconds: 5
            failureThreshold: 30  # jusqu'à 30 × 5 s = 150 s pour démarrer
```

Tant que la sonde startup n'a pas réussi, le kubelet ne pose **ni** la
liveness **ni** la readiness. Dès qu'elle réussit une fois, elle s'efface pour
toujours (jusqu'au prochain redémarrage), et la liveness reprend son rythme
serré. Si elle échoue 30 fois, le kubelet tue le conteneur, comme le ferait la
liveness : 150 s est la durée maximale de démarrage qu'on accepte.

![Avec la seule liveness, la boutique est tuée toutes les 15 à 20 s et ne démarre jamais ; avec la startup, elle démarre à 60 s, sans redémarrage](demarrage.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique dans le **labo complet**,
avec un démarrage de 60 s, et suit ses deux copies trois minutes, sans puis
avec sonde startup. Sortie complète : [`resultats.txt`](resultats.txt).

```text
== A. Sonde liveness seule (5 s × 3 échecs), démarrage de 60 s
  +30 s : copies prêtes 0/2, redémarrages 2
  +60 s : copies prêtes 0/2, redémarrages 4
  +90 s : copies prêtes 0/2, redémarrages 8
  +120 s : copies prêtes 0/2, redémarrages 8, CrashLoopBackOff
  +150 s : copies prêtes 0/2, redémarrages 10
  +180 s : copies prêtes 0/2, redémarrages 10, CrashLoopBackOff
```

Sans sonde startup, chaque copie est tuée au bout d'une vingtaine de secondes,
bien avant sa minute de démarrage : 2 redémarrages à 30 s (un par copie),
10 à 180 s, et **aucune copie prête**. Le kubelet espace ensuite les
relances, de plus en plus (10 s, 20 s, 40 s… jusqu'à 5 min, comme à la [page
II.3.2](../../../fondations/pod/vie/)), et le conteneur attend avec le motif
**`CrashLoopBackOff`**. (La page II.3.2 avait vu, pour un conteneur qui
s'arrêtait de lui-même, `Error` à sa place ; tué par la sonde, le conteneur
de la boutique affiche bien ce motif.) La boutique ne
démarrera jamais, et son journal ne dit rien d'anormal : elle était en train
de démarrer.

```text
== B. Sonde startup (5 s × 30 essais), puis liveness, démarrage de 60 s
  2 copies prêtes à +66 s : copies prêtes 2/2, redémarrages 0
```

Avec la sonde startup, les deux copies sont prêtes à 66 s : la minute de
démarrage, la connexion à la base, et l'attente de la sonde suivante (au
plus 5 s). Aucun redémarrage.

> [!TIP]
> `CrashLoopBackOff` ne veut pas dire « l'application plante ». Il veut dire
> « le conteneur s'arrête en boucle », que ce soit de lui-même ou tué par une
> sonde. `kubectl describe pod` tranche : `Liveness probe failed` et
> `Container … failed liveness probe, will be restarted` dans les
> événements désignent la sonde, un code de sortie dans `Last State` désigne
> l'application.

## Régler la patience

La sonde startup se règle sur le **pire** démarrage acceptable, pas sur le
démarrage habituel : son `failureThreshold × periodSeconds` doit le couvrir
largement. La garder sur la même adresse que la liveness (`/healthz`) est la
règle : les deux posent la même question (« le processus est-il en état de
servir ? »), seule la patience change.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Passer `DEMARRAGE_LENT` à `200s`, avec la sonde startup. Que se passe-t-il,
   et au bout de combien de temps ?
3. Remplacer la sonde startup par `initialDelaySeconds: 90` sur la liveness.
   La boutique démarre-t-elle ? Combien de temps une copie bloquée juste
   après son démarrage reste-t-elle sans être détectée ?

La [page suivante](../piege/) montre la sonde qui fait plus de mal que de
bien.
