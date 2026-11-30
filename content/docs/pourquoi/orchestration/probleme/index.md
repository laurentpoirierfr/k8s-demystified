---
title: "I.3.1 Ce qu'une machine ne sait pas faire"
weight: 1
---

# I.3.1 Ce qu'une machine ne sait pas faire

## Une machine sait relancer un conteneur

Une machine seule n'est pas démunie. Un moteur de conteneurs sait relancer
un conteneur qui s'arrête : c'est la **politique de redémarrage**
(`--restart=always`). systemd fait de même pour un service, et Docker
Compose décrit plusieurs conteneurs dans un fichier. Pour une application sur
un serveur, c'est souvent suffisant.

## La démonstration

Le script [`demo.sh`](demo.sh) lance la boutique avec `--restart=always`, la
tue, l'arrête, puis en lance trois copies. Sortie complète :
[`resultats.txt`](resultats.txt).

```text
== 1. Un conteneur tué est relancé (--restart=always)
avant      : running, redémarrages : 0, pid 152287
après kill : running, redémarrages : 1, pid 152402  (210 ms)

== 2. Un arrêt demandé n'est pas relancé
après stop : exited, redémarrages : 1, pid 0
```

Le processus tué (`kill -9`, une panne simulée) est relancé en 210 ms : un
nouveau processus, le même conteneur. Un arrêt demandé, lui, est respecté.

```text
== 3. Trois copies de la boutique
p-copie-1	0.0.0.0:18101->8080/tcp
p-copie-2	0.0.0.0:18102->8080/tcp
p-copie-3	0.0.0.0:18103->8080/tcp

localhost:18101 → pod 3468c618c17b
localhost:18102 → pod ad61c065b306
localhost:18103 → pod e1ad057e651b
une adresse commune aux trois copies : aucune
```

Trois copies, c'est trois ports choisis à la main, et un client qui doit les
connaître tous. Pour les répartir, il faudrait ajouter un répartiteur de
charge, et le mettre à jour à chaque copie ajoutée ou retirée.

## Ce qui dépasse une machine

![Trois serveurs, des copies de la boutique sur chacun, et les questions sans réponse : qui place les copies, qui relance celles d'un serveur tombé, qui en ajoute, qui les met à jour, comment les joindre](sans-orchestrateur.svg)

La politique de redémarrage ne voit qu'**une** machine. Dès que la boutique
s'étend sur plusieurs serveurs, chaque question devient un travail humain :

- **Placer** : sur quel serveur lancer la quatrième copie ? Celui qui a le
  plus de mémoire libre, à condition de savoir lequel c'est.
- **Remplacer** : si le serveur entier s'arrête, aucune politique de
  redémarrage ne s'exécute. Ses copies sont perdues jusqu'à ce qu'un humain
  les relance ailleurs.
- **Ajuster** : ajouter des copies pour Noël, puis les retirer en janvier.
- **Mettre à jour** : remplacer les copies une à une par la nouvelle version,
  vérifier que chacune démarre, et savoir revenir en arrière.
- **Joindre** : donner aux clients une adresse unique, qui suit les copies
  quand elles bougent.

Chacun de ces gestes s'automatise par un script. Mais il faut aussi que ce
script tourne en permanence, qu'il surveille chaque serveur, et qu'il ne
tombe pas avec eux. Écrire et maintenir ce programme, c'est écrire un
orchestrateur. La [page suivante](../orchestrateur/) montre celui que tout le
monde utilise.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Relancer la boutique avec `--restart=on-failure:3`, puis la tuer quatre
   fois de suite (`kill -9` sur le PID donné par `podman inspect`). Que
   devient-elle à la quatrième fois ?
3. Avec trois copies lancées à la main, arrêter `p-copie-2` : que voit un
   client qui l'utilisait ?
