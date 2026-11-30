---
title: "I.1.1 Une application, un serveur"
weight: 1
---

# I.1.1 Une application, un serveur

## Le serveur partagé

Le serveur de l'entreprise fait déjà tourner le back-office. Pour installer la
boutique, on se connecte en SSH, on installe ce qu'il faut avec le
gestionnaire de paquets, on copie le binaire, on écrit un fichier de service,
on ouvre un port. Tout ce que l'application demande se retrouve **mélangé dans
un seul système** : les bibliothèques, les versions des outils, les fichiers de
configuration, les utilisateurs, les ports.

![Un serveur partagé par deux applications : le back-office exige PostgreSQL 14, la boutique PostgreSQL 18, et le système n'en propose qu'un ; à droite, un serveur par application, chacun presque vide](serveur-partage.svg)

Tant que les deux applications veulent les mêmes choses, tout va bien. Le jour
où elles divergent, l'une des deux perd :

- **Les versions** : le paquet `postgresql` du système est en version 14 ou
  en version 18, pas les deux. Installer les deux est possible, mais c'est
  deux services, deux ports, deux dossiers de données et deux procédures de
  mise à jour, que quelqu'un doit connaître.
- **Les mises à jour** : mettre à jour une bibliothèque partagée pour la
  boutique peut casser le back-office, qu'on n'a pourtant pas touché.
- **Les ports** : les deux applications écoutent sur 8080 par défaut. La
  seconde ne démarre pas.
- **Les pannes** : si le back-office consomme toute la mémoire, la boutique
  tombe avec lui.

## « Ça marche sur mon poste »

Le développeur de la boutique a tout testé sur son poste, sous Ubuntu 26.04.
Le serveur, lui, tourne sous une autre distribution, installée il y a
plusieurs années. Les bibliothèques, les certificats, le fuseau horaire ou la
locale n'y sont pas les mêmes. L'application est la même ; **son
environnement ne l'est pas**, et c'est lui qui la fait échouer.

> [!NOTE]
> Go limite ce risque : un binaire Go compilé sans `cgo` ne dépend d'aucune
> bibliothèque du système. Mais l'application a aussi besoin de sa base, de
> certificats, de fichiers de configuration, et les autres applications de
> l'entreprise ne sont pas toutes écrites en Go.

## Le serveur « flocon de neige »

Le serveur a été configuré à la main, commande après commande, par plusieurs
personnes, pendant des années. Chacun a ajouté une option, un paquet, une
règle de pare-feu. Il est devenu **unique**, comme un flocon de neige
(*snowflake server*) : personne ne saurait le reconstruire à l'identique. Le
jour où il tombe, on découvre ce qu'il contenait.

## Un serveur par application : l'isolement au prix fort

La réponse classique est de ne plus partager : **un serveur par
application**. Plus de conflit de versions, plus de mise à jour qui casse le
voisin. Mais la facture change de forme :

| | Serveur partagé | Un serveur par application |
|---|---|---|
| Conflits entre applications | ❌ fréquents | ✅ aucun |
| Utilisation des machines | ✅ bonne | ❌ chaque serveur est dimensionné pour le pic, et attend le reste du temps |
| Coût et délai d'une nouvelle application | ✅ faible | ❌ une machine à commander, installer, maintenir |
| Reconstruire après une panne | ❌ à la main | ❌ à la main aussi |

Le dernier point montre que le vrai problème n'est pas seulement le partage :
c'est que **l'environnement d'une application n'est décrit nulle part**. Il
est dans la tête de ceux qui ont installé le serveur. La
[page suivante](../conteneurs/) montre les deux réponses techniques qui ont
suivi : la machine virtuelle, puis le conteneur.
