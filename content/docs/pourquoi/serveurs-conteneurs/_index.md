---
title: "I.1 Des serveurs aux conteneurs"
bookCollapseSection: true
weight: 1
---

# Chapitre I.1 — Des serveurs aux conteneurs

Avant Kubernetes, il y a un problème plus ancien : faire tourner une
application ailleurs que sur le poste de celui qui l'a écrite, à côté
d'autres applications qui ont d'autres besoins. Les conteneurs ont réglé une
bonne partie de ce problème. Ce chapitre montre lesquelles, ce qu'est vraiment
un conteneur (pas une petite machine virtuelle), et ce qu'il laisse sans
réponse : c'est précisément ce que Kubernetes vient régler.

## Le fil rouge : installer la boutique sur le serveur de l'entreprise

L'API de la boutique est prête : un programme Go et une base PostgreSQL 18.
L'entreprise a déjà un serveur, sur lequel tourne le back-office, une
application plus ancienne qui exige PostgreSQL 14. On installe la boutique
à côté.

| Situation | Ce qui peut mal tourner |
|---|---|
| La boutique veut PostgreSQL 18, le back-office PostgreSQL 14 | une seule version installée par le gestionnaire de paquets ; deux versions, c'est deux services, deux ports, deux dossiers de données, à la main |
| Le développeur a testé sur son poste (Ubuntu 26.04) | le serveur a un autre système, d'autres bibliothèques : « ça marche sur mon poste » |
| On met à jour le système pour la boutique | le back-office, qu'on n'a pas touché, ne démarre plus |
| Le serveur a été configuré à la main il y a trois ans | personne ne sait le reconstruire à l'identique s'il tombe |

Résultats clés de la démonstration, sur le poste de l'auteur :

| Mesure | Résultat |
|---|---|
| PostgreSQL 14 et 18 sur la même machine | ✅ côte à côte, chacun dans son conteneur, sans rien installer sur l'hôte |
| Noyau vu par le conteneur | le même que l'hôte (`7.0.0-44-generic`) : un conteneur n'a pas de noyau à lui |
| Le conteneur de la boutique, vu de l'hôte | un processus ordinaire, `/boutique`, 12 Mio de mémoire |
| Taille de l'image de la boutique | 16 Mo, contre 913 Mo pour l'image Go qui sert à la construire |
| Démarrage, de `run` à la première réponse HTTP | de 100 à 210 ms, médiane d'environ 130 ms |

## Plan du chapitre

1. [Une application, un serveur](serveur/) : ce qui coince quand plusieurs
   applications partagent un serveur, et ce que coûte la solution d'un
   serveur par application.
2. [Machines virtuelles et conteneurs](conteneurs/) : deux façons d'isoler ;
   ce qu'est vraiment un conteneur, démontré sur le poste.
3. [Ce que les conteneurs ne règlent pas](limites/) : plusieurs serveurs,
   des pannes, des mises à jour ; l'image du port, qui suivra tout le livre.
