---
title: "I.3 L'orchestration"
bookCollapseSection: true
weight: 3
---

# Chapitre I.3 — L'orchestration

Le [chapitre I.2](../docker/) a produit une image de la boutique, publiée et
prête à lancer. Lancer **un** conteneur sur **une** machine est réglé. Mais la
boutique doit tenir la charge, survivre aux pannes et évoluer sans coupure :
il lui faut plusieurs copies, sur plusieurs machines, et quelqu'un pour
décider en permanence où elles tournent. Ce quelqu'un est un **orchestrateur**.
Ce chapitre montre ce qu'il fait, en le faisant faire à Kubernetes dans le
labo, et dit quand on peut s'en passer.

## Le fil rouge : Noël approche

Les ventes de Noël vont tripler le trafic. La boutique doit passer d'une copie
à plusieurs, sur plusieurs serveurs, sans s'arrêter.

| Situation | Sans orchestrateur |
|---|---|
| Le processus de la boutique plante | la machine le relance, si on le lui a demandé |
| Un serveur tombe à 3 h du matin | ses copies restent mortes jusqu'au matin |
| Le trafic triple | quelqu'un lance des copies, choisit leurs ports, met à jour le répartiteur |
| Un serveur doit être mis à jour | quelqu'un déplace ses copies à la main |
| On déploie une nouvelle version | un script maison, et l'espoir de pouvoir revenir en arrière |

Résultats clés des démonstrations :

| Geste | Sans orchestrateur (Podman) | Avec Kubernetes (labo) |
|---|---|---|
| Une copie meurt | relancée en 210 ms, sur la même machine | remplaçante créée en 90 ms, prête en 566 ms |
| Trois copies, une adresse | trois ports, aucune adresse commune | un Service, 60 requêtes réparties sur 6 copies |
| De trois à six copies | à la main | une commande, prêtes en 663 ms |
| Vider un serveur | à la main | `drain` : copies déplacées en 7,2 s |
| Nouvelle version, puis retour | script maison | 1,9 s, puis 2,3 s pour revenir |

## Plan du chapitre

1. [Ce qu'une machine ne sait pas faire](probleme/) : ce que règle déjà
   `--restart=always`, et tout ce qu'il laisse sans réponse.
2. [Ce que fait un orchestrateur](orchestrateur/) : la boucle de
   réconciliation, et six gestes de Kubernetes démontrés dans le labo.
3. [Kubernetes, et quand s'en passer](kubernetes/) : d'où il vient, ce qu'il
   coûte, et les autres façons de faire tourner des conteneurs.
