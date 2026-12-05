---
title: "II.4 Deployments et ReplicaSets"
bookCollapseSection: true
weight: 4
---

# Chapitre II.4 — Deployments et ReplicaSets

Un pod est jetable ([chapitre II.3](../pod/)). Ce qui fait vivre une
application, c'est le **Deployment** : il garde le bon nombre de copies, les
remplace quand elles disparaissent, et surtout **met à jour** l'application
copie par copie, sans l'arrêter, avec un retour arrière en une commande. Ce
chapitre ouvre le Deployment, le regarde travailler, et mesure ce que veut
dire « sans coupure ».

## Le fil rouge : passer la boutique de 0.1.0 à 0.2.0 en pleine journée

La boutique tourne en quatre copies. Une nouvelle version, la 0.2.0, est
publiée sur GHCR. On veut la déployer pendant que les clients passent
commande, sans qu'aucun ne voie d'erreur.

| Situation | Ce qui peut mal tourner |
|---|---|
| On remplace les copies | trop d'un coup, et il n'en reste plus assez pour servir |
| Une copie s'arrête | des requêtes lui arrivent encore, et échouent |
| La nouvelle version ne démarre pas | l'application tombe, faute de copies saines |
| On veut revenir en arrière | il faut savoir vers quoi, et vite |

Résultats clés des démonstrations, dans le labo léger :

| Mesure | Résultat |
|---|---|
| De 4 à 8 copies, puis à 2 | 1,6 s, puis 0,14 s ; toujours un seul ReplicaSet |
| ReplicaSet supprimé | recréé par le Deployment, 2 copies prêtes en 1,9 s |
| Mise à jour sous trafic, sans précaution | 2 à 4 erreurs pour environ 600 requêtes (4 passages) |
| Avec sonde et 5 s d'arrêt propre | 4 à 5 erreurs : pas mieux |
| Avec sonde et 15 s d'arrêt propre | **0 erreur, sur les 4 passages** |
| Image inexistante | mise à jour bloquée au bout de 60 s ; 20 appels sur 20 servis ; `rollout undo` |

## Plan du chapitre

1. [Deployment, ReplicaSet, pods](chaine/) : qui possède qui, passer à
   l'échelle, et ce qui se passe quand on supprime un maillon.
2. [La mise à jour progressive](mise-a-jour/) : une copie à la fois, et ce
   qu'il faut pour que les clients ne voient rien.
3. [Revenir en arrière](retour/) : l'historique, une mise à jour qui se
   bloque, et `rollout undo`.
