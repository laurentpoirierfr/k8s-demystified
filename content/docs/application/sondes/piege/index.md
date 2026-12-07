---
title: "III.4.3 La mauvaise sonde"
weight: 3
---

# III.4.3 La mauvaise sonde

## Une erreur répandue

La boutique ne sert à rien sans sa base. D'où une idée tentante : faire
vérifier la base par la sonde **liveness**, en la pointant sur `/readyz`.
« Si la base ne répond pas, la boutique ne va pas bien, qu'on la
redémarre. »

Mais redémarrer la boutique ne répare pas PostgreSQL. Et quand la base
tombe, elle tombe pour **toutes** les copies à la fois : la sonde les tue
toutes ensemble, et une panne de base devient une panne de boutique, qui
dure plus longtemps que la première.

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique dans le **labo complet**,
arrête PostgreSQL 150 s (son Deployment passe à 0 copie), puis le relance, et
recommence avec trois réglages. Sortie complète :
[`resultats.txt`](resultats.txt).

**A. Le réglage du chapitre** : liveness sur `/healthz`, readiness sur
`/readyz`.

```text
== A. liveness /healthz, readiness /readyz
  au départ : copies prêtes 2/2, redémarrages 0
  base arrêtée, +30 s : copies prêtes 0/2, redémarrages 0
  base arrêtée, +150 s : copies prêtes 0/2, redémarrages 0
  base revenue : 2 copies prêtes en 5 s ; copies prêtes 2/2, redémarrages 0
```

La base arrêtée, la readiness échoue : les deux copies sortent du Service.
Les clients reçoivent une erreur immédiate (le Service n'a plus personne
derrière lui), plutôt que d'attendre une boutique qui ne peut pas répondre.
La liveness, elle, voit des processus en bonne santé, et ne tue personne. La
base revenue, les copies reviennent **en 5 s**, sans un redémarrage.

**B. La liveness sur `/readyz`**, avec la sonde startup :

```text
== B. liveness /readyz : la sonde de vie dépend de la base
  au départ : copies prêtes 2/2, redémarrages 0
  base arrêtée, +30 s : copies prêtes 0/2, redémarrages 2
  base arrêtée, +150 s : copies prêtes 0/2, redémarrages 2
  base revenue : 2 copies prêtes en 8 s ; copies prêtes 2/2, redémarrages 2
```

En moins de 30 s, les **deux** copies sont tuées. Elles redémarrent, et leur
initialisation attend la base : `/healthz` répond 503, et la sonde startup
patiente. La panne a duré 150 s, et la sonde startup en tolère 150 : de
justesse, elle ne les a pas tuées une deuxième fois. Le retour prend 8 s :
il faut, cette fois, refaire l'initialisation.

**C. La liveness sur `/readyz`, sans sonde startup**, le réglage qu'on
trouve souvent :

```text
== C. liveness /readyz, sans sonde startup
  au départ : copies prêtes 2/2, redémarrages 1
  base arrêtée, +30 s : copies prêtes 0/2, redémarrages 2
  base arrêtée, +60 s : copies prêtes 0/2, redémarrages 6
  base arrêtée, +90 s : copies prêtes 0/2, redémarrages 8
  base arrêtée, +120 s : copies prêtes 0/2, redémarrages 8, CrashLoopBackOff
  base arrêtée, +150 s : copies prêtes 0/2, redémarrages 9, CrashLoopBackOff
  base revenue : 2 copies prêtes en 98 s ; copies prêtes 2/2, redémarrages 11
```

Une copie avait déjà été redémarrée **avant** la panne, pendant son
déploiement : `/readyz` échoue tant que la boutique démarre, et rien ne
protège ce démarrage. Puis la base tombe, et les copies sont tuées en
boucle, jusqu'au `CrashLoopBackOff`. Le pire vient après : la base est
revenue, mais les copies attendent la fin de leur délai de relance, qui a
grandi à chaque échec. La boutique revient **en 98 s** au lieu de 5 : une
panne de base de deux minutes et demie en a coûté plus de quatre.

![Base arrêtée 150 s : avec la liveness sur /healthz, les copies sont retirées sans être tuées et reviennent en 5 s ; avec la liveness sur /readyz, elles sont tuées, et sans sonde startup reviennent en 98 s](piege.svg)

## La règle

Chaque sonde pose **sa** question, et une seule :

| Sonde | Question | Vérifie | Ne vérifie pas |
|---|---|---|---|
| startup | as-tu fini de démarrer ? | l'initialisation du processus | — |
| liveness | es-tu vivant ? | le processus lui-même | ses dépendances |
| readiness | peux-tu servir maintenant ? | ce dont il a besoin pour servir (sa base, un arrêt en cours) | — : elle ne tue pas |

La liveness ne doit échouer que pour une raison qu'**un redémarrage
répare**. Une base, un cache, une autre API absents : un redémarrage n'y
change rien, ce sont des affaires de readiness, ou de l'application elle-même
(réessayer, répondre en mode dégradé). Et même la readiness doit vérifier ses
dépendances avec mesure : si toutes les copies dépendent du même service,
elles sortiront toutes du Service ensemble, comme ici.

> [!TIP]
> Dans le doute, une liveness **absente** vaut mieux qu'une liveness
> **fausse** : sans elle, un processus bloqué reste bloqué (page III.4.1) ;
> avec une mauvaise, une panne passagère devient une panne longue, sur toutes
> les copies à la fois.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Dans le réglage A, appeler `curl http://boutique/produits` depuis le pod
   `client` pendant la panne de base. Quelle erreur reçoit le client ? Et
   sans sonde readiness ?
3. Allonger la panne à 200 s dans le réglage B. Que fait la sonde startup ?

## Ce qu'il faut retenir du chapitre

- **`Running` ne veut pas dire « répond »** : sans sonde, le kubelet ne
  relance qu'un processus arrêté. Une copie bloquée, sans liveness, reste
  bloquée indéfiniment (III.4.1).
- **Trois sondes, trois réponses** : la startup protège le démarrage, la
  liveness redémarre le conteneur, la readiness le retire des Services sans le
  tuer.
- **La liveness redémarre, la readiness met de côté.** Une copie bloquée est
  redémarrée en une vingtaine de secondes (3 × 5 s, plus le délai de la
  requête) ; une copie qui ne peut pas servir est retirée, puis revient.
- **Un démarrage lent demande une sonde startup**, pas un
  `initialDelaySeconds` : sans elle, une boutique qui met 60 s à démarrer est
  tuée en boucle et finit en `CrashLoopBackOff` sans jamais servir (III.4.2).
- **La liveness ne vérifie jamais une dépendance** : pointée sur la base,
  elle a tué toutes les copies à la fois, et transformé 150 s de panne de base
  en 98 s de panne supplémentaire (III.4.3).
- **Une sonde est légère et rapide** : pas de calcul, une réponse en moins
  d'une seconde, appelée toutes les quelques secondes sur chaque copie.

Le chapitre III.5 réserve à la boutique le processeur et la mémoire dont elle
a besoin, et ajoute des copies quand la charge monte.
