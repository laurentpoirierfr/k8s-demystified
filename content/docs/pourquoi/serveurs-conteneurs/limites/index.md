---
title: "I.1.3 Ce que les conteneurs ne règlent pas"
weight: 3
---

# I.1.3 Ce que les conteneurs ne règlent pas

## Le conteneur standard

Le mot *conteneur* n'a pas été choisi au hasard. Avant les conteneurs
maritimes, un navire se chargeait en vrac : sacs, tonneaux, caisses de toutes
les tailles, chacun manipulé à la main. Le conteneur standard a tout changé
sans rien savoir de ce qu'il transporte : mêmes dimensions, mêmes points
d'accroche, et toutes les grues, tous les navires et tous les camions savent
le déplacer.

Le conteneur logiciel fait la même promesse. Que l'application soit écrite
en Go, en Java ou en Python, qu'elle ait besoin de PostgreSQL 14 ou 18, elle
voyage dans une image au **format standard**, et tout moteur de conteneurs la
lance de la même façon, sur le poste du développeur comme sur le serveur. Les
problèmes de la [page I.1.1](../serveur/) disparaissent : plus de conflit de
versions, plus de « ça marche sur mon poste », et l'environnement de
l'application est décrit dans un fichier.

## Ce qu'il reste à régler

Noël approche. La boutique ne tient plus sur un seul serveur : il en faut
trois, et plusieurs copies de l'API. Sur chaque serveur, `podman run` lance
un conteneur. Mais **qui décide** du reste ?

| Question | Avec des conteneurs seuls | Dans le livre |
|---|---|---|
| Sur quel serveur lancer chaque conteneur ? | quelqu'un choisit, serveur par serveur | II.1, II.3 |
| Un serveur tombe à 3 h du matin : qui relance ses conteneurs ailleurs ? | personne, jusqu'au matin | II.2, II.4 |
| Le trafic double : qui ajoute des copies de l'API ? | quelqu'un, à la main | II.4, III.5 |
| Les copies changent d'adresse à chaque relance : comment les trouver ? | des adresses écrites dans des fichiers | II.5, III.3 |
| Nouvelle version : comment la déployer sans coupure, et revenir en arrière ? | un script maison | II.4, V.3 |
| Où ranger la configuration, les mots de passe et les données de PostgreSQL ? | des variables passées à la main, un dossier sur un serveur | III.1, III.2 |

Chaque réponse « à la main » marche avec un serveur et une application. Avec
dix serveurs, cinquante applications et des pannes la nuit, elle ne marche
plus. Il faut un outil qui **surveille en permanence** l'ensemble et prenne
ces décisions à notre place : un **orchestrateur**. Kubernetes est le plus
répandu. Le [chapitre I.3](../../orchestration/) détaillera ce qu'on attend de lui ; le
[chapitre I.2](../../docker/) aura d'abord montré comment on construit et on publie une image.

## L'image du port

Pour parler de Kubernetes sans jargon, ce livre file une seule image, celle
d'un **port**.

![Le port est le cluster, les navires les nodes, les conteneurs les pods, la capitainerie le control plane, le plan de chargement l'état voulu](port.svg)

- **Le port est le cluster** : l'ensemble des machines que Kubernetes gère
  comme un tout.
- **Les navires sont les nodes** : les serveurs, physiques ou virtuels, qui
  portent réellement les applications. On en ajoute, on en retire, il arrive
  qu'un navire coule.
- **Les conteneurs sont les pods** : les applications qu'on embarque. Un pod
  regroupe un ou plusieurs conteneurs qui voyagent ensemble (chapitre II.3).
- **La capitainerie est le control plane** : elle ne porte aucun conteneur.
  Elle sait ce qui doit être chargé, choisit le navire de chaque conteneur, et
  replace ceux d'un navire qui disparaît (chapitre II.1).
- **Le plan de chargement est l'état voulu** : on ne dit pas à la capitainerie
  « charge ce conteneur sur ce navire », on lui donne le plan, « trois copies
  de la boutique, une base PostgreSQL », et elle fait en sorte que le port lui
  ressemble, en permanence. Ce sont les manifestes du chapitre II.2.

> [!NOTE]
> Toute image a ses limites. Un pod n'est pas tout à fait un conteneur
> maritime : il peut en contenir plusieurs, et il ne change jamais de navire.
> Quand son navire coule, la capitainerie crée un nouveau pod, identique, sur
> un autre navire. Le
> livre le dira à chaque fois que l'image trompe.

## Ce qu'il faut retenir du chapitre

- **Le problème est l'environnement, pas le code.** Une application échoue
  ailleurs parce que ses dépendances, sa configuration et son système n'y sont
  pas les mêmes, et qu'ils ne sont décrits nulle part.
- **Un conteneur est un processus isolé, pas une petite machine virtuelle.**
  Les espaces de noms limitent ce qu'il voit, les cgroups ce qu'il consomme ;
  le noyau est celui de l'hôte.
- **L'image décrit l'environnement dans un fichier.** Elle voyage au format
  standard et démarre partout de la même façon : 16 Mo et environ 130 ms pour
  l'API de la boutique.
- **Le partage du noyau est la limite de l'isolation.** Utilisateur non root
  dans l'image, moteur sans droits root, et des machines virtuelles quand les
  occupants ne se font pas confiance.
- **Les conteneurs ne disent ni où, ni combien, ni que faire en cas de
  panne.** C'est le rôle d'un orchestrateur : la capitainerie du port, que le
  reste du livre construit pas à pas.
