---
title: "I.2 Docker en 20 minutes"
bookCollapseSection: true
weight: 2
---

# Chapitre I.2 — Docker en 20 minutes

Le [chapitre I.1](../serveurs-conteneurs/) a montré ce qu'est un conteneur.
Celui-ci montre les trois gestes qui le rendent utile : **construire une
image** à partir d'un fichier, **la lancer** et la piloter comme conteneur, et
**la publier** dans un registre d'où n'importe quelle machine la récupère.
Kubernetes ne fait rien d'autre que lancer des images publiées : tout ce qui
suit dans le livre repose sur ces trois gestes.

Le chapitre utilise Podman, qui reprend les commandes de Docker à
l'identique : `podman build`, `podman run`, `podman push`. Chaque
démonstration fonctionne aussi avec Docker (`MOTEUR=docker ./demo.sh`).

## Le fil rouge : de la boutique sur un poste à une image publiée

L'API de la boutique existe en code Go. Il faut en faire une image que le
labo, puis un vrai cluster, pourront lancer.

| Situation | Ce qui peut mal tourner |
|---|---|
| On construit l'image avec la chaîne Go dedans | une image d'un gigaoctet, avec un shell et le code source, à télécharger sur chaque serveur |
| On change une ligne de code | tout se reconstruit, faute d'avoir rangé le Dockerfile dans le bon ordre |
| On arrête le conteneur pendant une commande | la requête en cours est coupée, faute d'arrêt propre |
| On déploie `boutique:latest` | personne ne sait quelle version tourne, et elle change sous nos pieds |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Image à une étape ou à deux étapes | 1 185 Mo avec Go, un shell et le code source ; 16 Mo sans aucun des trois |
| Reconstruction | 20,2 s sans cache ; 3,3 s si rien n'a changé ; 16,7 s après une ligne de Go modifiée |
| `stop` ou `kill` sur la boutique | arrêt propre en 5,1 s, code 0 ; mort en 0,12 s, code 137, sans rien journaliser |
| Même tag repoussé avec une autre image | le tag donne la version 2.0.0, l'empreinte d'origine toujours la 1.0.0 |
| Image publiée par la CI | `ghcr.io/laurentpoirierfr/boutique:0.1.0`, `linux/amd64` et `linux/arm64`, sans compte |

## Plan du chapitre

1. [L'image : un Dockerfile, des couches](image/) : construire l'image de la
   boutique, profiter du cache, et ne livrer que le binaire.
2. [Le conteneur : lancer, observer, arrêter](conteneur/) : réseau, ports,
   journaux, états d'un conteneur, et la différence entre `stop` et `kill`.
3. [Le registre : nommer, publier, récupérer](registre/) : anatomie d'un nom
   d'image, tag ou empreinte, et l'image publiée par GitHub Actions.
