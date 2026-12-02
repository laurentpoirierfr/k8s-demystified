---
title: "II.3 Le Pod, la brique de base"
bookCollapseSection: true
weight: 3
---

# Chapitre II.3 — Le Pod, la brique de base

Kubernetes ne lance jamais un conteneur seul : il lance des **pods**. Un pod
est un petit groupe de conteneurs qui vivent ensemble, sur le même nœud, avec
la même adresse réseau et des volumes partagés. C'est la plus petite chose que
Kubernetes sait placer, démarrer, surveiller et arrêter. Ce chapitre montre de
quoi un pod est fait, comment il démarre, vit et redémarre, et pourquoi on n'en
écrit presque jamais un à la main.

## Le fil rouge : la boutique ne doit démarrer qu'avec sa base

Jusqu'ici, la boutique démarrait seule et réessayait de joindre sa base. Un
pod sait faire mieux : un **conteneur d'initialisation** attend que la base
réponde, et la boutique ne démarre qu'après lui.

| Situation | Ce qui se passe |
|---|---|
| Deux conteneurs doivent se parler | dans un pod, ils se joignent par `localhost` |
| Un conteneur doit lire ce qu'un autre écrit | un volume partagé, monté dans les deux |
| La boutique ne doit pas démarrer avant la base | un conteneur d'initialisation attend `pg_isready` |
| Un conteneur plante en boucle | Kubernetes le relance, en espaçant de plus en plus ses essais |
| On supprime un pod créé à la main | il est perdu : personne ne le recrée |

Résultats clés des démonstrations, dans le labo :

| Mesure | Résultat |
|---|---|
| Trois conteneurs d'un pod | une seule IP, un seul nom, `localhost` commun, un volume partagé |
| Sur le nœud | un « bac à sable » par pod, porté par l'image `registry.k8s.io/pause:3.10.2` |
| Conteneur d'initialisation | `Init:0/1` jusqu'à la base, lancée à 16 s ; boutique `Running` à 23 s |
| Conteneur qui échoue sans cesse | relancé à 4, 15, 46 puis 103 s : l'attente double |
| `restartPolicy: Always` sur un conteneur qui réussit | relancé quand même : 2 redémarrages en 30 s |
| Modifier l'environnement d'un pod | refusé : `pod updates may not change fields other than…` |

## Plan du chapitre

1. [Anatomie d'un pod](anatomie/) : ce que partagent ses conteneurs, et le
   conteneur `pause` qu'on ne voit pas.
2. [La vie d'un pod](vie/) : conteneurs d'initialisation, phases, politiques
   de redémarrage et délai d'attente croissant.
3. [Pourquoi pas à la main](a-la-main/) : un pod se modifie à peine et ne
   revient pas ; les contrôleurs qui les créent pour nous.
