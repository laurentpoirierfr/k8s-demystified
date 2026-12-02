---
title: "II.3.3 Pourquoi pas à la main"
weight: 3
---

# II.3.3 Pourquoi pas à la main

## Un pod est jetable

Les deux pages précédentes ont écrit des pods à la main, pour les observer. En
pratique, on ne le fait presque jamais. Un pod est conçu pour être **jetable** :
il ne se modifie presque pas, il ne survit pas à son nœud, et rien ne le recrée
s'il disparaît. Ce sont des propriétés voulues : un pod qu'on ne répare jamais,
qu'on remplace, est toujours dans un état connu.

## La démonstration

Le script [`demo.sh`](demo.sh) crée un pod nu, `nu`, et un Deployment d'une
copie, `geree`, puis essaie de les modifier et de les supprimer. Sortie
complète : [`resultats.txt`](resultats.txt).

**Modifier un pod** :

```text
$ kubectl set env pod/nu LOG_LEVEL=DEBUG
  refusé : spec: Forbidden: pod updates may not change fields other than
$ kubectl label pod/nu equipe=boutique
  pod/nu labeled
$ kubectl set image pod/nu nu=…/boutique:0.1.0   (même image : accepté)
  (aucune sortie : aucun changement)
```

La `spec` d'un pod est presque entièrement **figée** une fois le pod créé. Le
message complet énumère les rares exceptions : l'image des conteneurs, quelques
délais et tolérances. Pour changer une variable d'environnement, une
commande ou une ressource, il faut un **autre pod**. Les étiquettes et les
annotations, elles, restent modifiables : elles sont dans `metadata`, pas dans
`spec`.

**Supprimer un pod** :

```text
pod nu supprimé ; 10 s plus tard :
  pods "nu" not found
pod du Deployment geree supprimé :
  avant : geree-7c7ff9bb48-5f2dk   10.244.1.4
  après : geree-7c7ff9bb48-jjp9b   10.244.1.5
```

Le pod nu est perdu : personne ne le surveillait. Celui du Deployment est
remplacé, mais par **un autre pod** : autre nom, autre adresse IP. Un pod
n'est jamais « réparé » ni « déplacé » ; il est remplacé. D'où une règle :
**on ne joint jamais un pod par son nom ou son adresse**, qui changent à chaque
remplacement, mais par un Service (chapitre II.5).

## Qui crée les pods

![Qui crée les pods : Deployment pour l'API, StatefulSet pour la base, DaemonSet pour un pod par nœud, Job et CronJob pour les tâches ; un pod nu n'est recréé par personne](controleurs.svg)

On décrit un **contrôleur**, qui contient un modèle de pod (`template`), et le
contrôleur crée, surveille et remplace les pods à notre place. Chaque contrôleur
répond à un besoin :

| Contrôleur | Pour | Dans le livre |
|---|---|---|
| Deployment | des copies interchangeables d'un service sans état : l'API de la boutique | II.4 |
| StatefulSet | des pods qui gardent un nom et un disque : PostgreSQL | III.2 |
| DaemonSet | un pod sur chaque nœud : kube-proxy, le plugin réseau, un agent de journaux | IV.3 |
| Job, CronJob | une tâche qui doit se terminer, maintenant ou à heure fixe : une sauvegarde | III.2 |

Les pods écrits à la main gardent deux usages : **essayer** quelque chose, et
**dépanner**, avec un pod jetable lancé le temps d'une commande :
`kubectl run outil --rm -it --image=docker.io/library/alpine:3.22 -- sh`.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Lire le message complet du refus : `kubectl set env pod/nu LOG_LEVEL=DEBUG`
   sur un pod nu. Quels champs de la `spec` peut-on encore modifier ?
3. Créer un Job qui affiche la date et se termine :
   `kubectl create job date --image=docker.io/library/alpine:3.22 -- date`.
   Quelle `restartPolicy` Kubernetes a-t-il choisie ? Que montre
   `kubectl get pods` une fois le Job terminé ?

## Ce qu'il faut retenir du chapitre

- **Un pod est la plus petite chose que Kubernetes place et fait tourner.**
  Ses conteneurs partagent une adresse IP, `localhost` et des volumes, sur le
  même nœud ; chacun garde son image et ses fichiers.
- **Le conteneur `pause` porte le réseau du pod.** Un conteneur qui redémarre
  garde donc l'adresse du pod.
- **Les conteneurs d'initialisation passent d'abord, un par un, jusqu'au
  bout.** La boutique ne démarre qu'une fois la base joignable.
- **Un conteneur qui plante est relancé, de plus en plus tard.** L'attente
  double à chaque échec, jusqu'à 5 minutes ; et `Always` relance même un
  conteneur qui a réussi.
- **Un pod est jetable : il ne se modifie presque pas et ne revient pas.** On
  décrit un contrôleur (Deployment, StatefulSet, DaemonSet, Job), qui crée et
  remplace les pods, et l'on joint les pods par un Service, jamais par leur
  adresse.
