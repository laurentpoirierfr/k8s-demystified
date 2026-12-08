---
title: "III.5 Requests, limits et autoscaling"
bookCollapseSection: true
weight: 5
---

# Chapitre III.5 — Requests, limits et autoscaling

Un nœud n'a qu'un nombre fini de processeurs et de mémoire, et les pods se
les partagent. Ce chapitre apprend à la boutique à dire ce qu'il lui faut
(**requests**), ce qu'elle ne doit pas dépasser (**limits**), et à grandir
toute seule quand la charge monte (**HorizontalPodAutoscaler**).

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), où metrics-server mesure la
consommation des pods. La boutique 0.4.0 y simule une requête coûteuse en
processeur (`GET /calcul`) et une fuite de mémoire (`POST /memoire`). La
configuration de référence est [`boutique.yaml`](boutique.yaml).

## Le fil rouge : la boutique le soir des soldes

| Situation | Ce qu'il faut savoir |
|---|---|
| Où placer chaque copie de la boutique ? | les requests, ce que le nœud offre, `Pending` |
| Une copie s'emballe et prend tout le processeur du nœud | la limit de processeur, et l'étranglement |
| Une fuite de mémoire | la limit de mémoire, `OOMKilled` |
| Le nœud manque de mémoire : qui part ? | les classes de QoS |
| Les soldes commencent | l'HPA : plus de copies, puis moins |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| La boutique au repos | 1m consommé pour 100m réservés, par copie |
| Une copie qui demande 4 processeurs | `Pending` : `3 Insufficient cpu` |
| 20 copies de 500m, qui ne consomment rien | 5 placées, 15 `Pending` |
| Un calcul d'environ 270 ms, sous une limite de 100m | 2 500 à 3 700 ms ; 0 redémarrage |
| 150 Mi retenus sous une limite de 128 Mi | `OOMKilled`, code 137, conteneur relancé |
| PostgreSQL, ni request ni limit | `BestEffort` : le premier expulsé |
| HPA, 3 clients sans arrêt | 2 → 6 → 10 copies en 61 s ; 63 % au maximum de 10 |
| HPA, clients arrêtés | retour à 2 copies 107 s plus tard (fenêtre de 60 s) |

## Plan du chapitre

1. [Réserver](requests/) : les requests et le planificateur.
2. [Plafonner](limits/) : les limits, l'étranglement, `OOMKilled`, les
   classes de QoS.
3. [Grandir avec la charge](hpa/) : l'HorizontalPodAutoscaler.
