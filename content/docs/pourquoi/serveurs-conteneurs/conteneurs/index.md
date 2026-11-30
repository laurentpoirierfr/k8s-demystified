---
title: "I.1.2 Machines virtuelles et conteneurs"
weight: 2
---

# I.1.2 Machines virtuelles et conteneurs

## La machine virtuelle : un serveur dans le serveur

Une machine virtuelle (VM) découpe un serveur physique en plusieurs serveurs
logiciels. Un **hyperviseur** partage le matériel entre elles, et chacune
démarre **son propre système d'exploitation complet**, avec son noyau, ses
paquets, ses services. Le back-office et la boutique ont chacun leur VM : plus
de conflit de versions, et un seul serveur physique, mieux rempli.

L'isolation est forte : chaque VM a son noyau, un défaut dans l'une ne touche
pas l'autre. Mais chaque VM embarque un système entier, qui occupe de la
mémoire et du disque, démarre comme un vrai serveur, et **reste à installer, à
mettre à jour et à configurer**, comme avant. Le « flocon de neige » de la
[page précédente](../serveur/) existe toujours : il est simplement devenu
virtuel.

![Trois empilements : serveur physique, machines virtuelles avec un système invité complet par application, conteneurs qui partagent le noyau de l'hôte et n'embarquent que l'application et ses dépendances](empilement.svg)

## Le conteneur : un processus isolé

Un conteneur n'est **pas** une petite machine virtuelle. C'est un processus
ordinaire de l'hôte, lancé avec deux mécanismes du noyau Linux :

- les **espaces de noms** (*namespaces*) décident de **ce que le processus
  voit** : ses propres numéros de processus, son nom de machine, ses
  interfaces réseau, son système de fichiers, ses utilisateurs ;
- les **groupes de contrôle** (*cgroups*) décident de **ce qu'il peut
  consommer** : mémoire, processeur, entrées-sorties.

Il n'y a pas de second noyau, pas de système à démarrer : le conteneur
démarre aussi vite que le programme qu'il contient. Ce qu'il apporte avec lui,
c'est son **image** : le système de fichiers de l'application, avec ses
bibliothèques et ses outils, mais sans noyau. L'image se construit à partir
d'un fichier texte, versionné avec le code : l'environnement de l'application
est enfin **décrit quelque part**. Le [chapitre I.2](../../docker/) montre comment
on la construit.

## La démonstration

Le script [`demo.sh`](demo.sh) le montre sur le poste, avec Podman (ou
Docker) : deux versions de PostgreSQL côte à côte, ce que voit un conteneur,
comment l'hôte le voit, ses limites, la taille des images et le temps de
démarrage de l'API boutique. Sortie complète : [`resultats.txt`](resultats.txt).
Conditions : Podman 5.7 sans droits root, noyau Linux 7.0, 16 processeurs,
images déjà téléchargées.

**Deux versions de PostgreSQL**, sans rien installer sur l'hôte :

```text
demo-pg14  14.25
demo-pg18  18.7
hôte       aucun PostgreSQL installé
```

**Ce que voit un conteneur** : le noyau de l'hôte, mais son propre nom de
machine, sa propre distribution (Alpine sur un hôte Ubuntu) et presque aucun
processus. La commande lancée y porte le numéro 1, comme le premier processus
d'un système qui vient de démarrer.

```text
                             hôte                     conteneur
noyau (uname -r)             7.0.0-44-generic         7.0.0-44-generic
nom de machine               dagobah                  boutique
processus visibles           484                      3
PID de la commande           (plusieurs milliers)     1
distribution (os-release)    ubuntu 26.04             alpine 3.22.8
```

Les trois processus visibles sont le shell, `ps` et `wc` de la commande
elle-même : rien d'autre ne tourne dans ce conteneur.

**Ce que voit l'hôte** : le conteneur de la boutique est un processus comme
un autre, que `ps` liste avec sa mémoire.

```text
PID vu par l'hôte : 63017
ps sur l'hôte     : pid 63017, utilisateur 165531, 12 Mio de mémoire, commande /boutique
PID vu dans le conteneur : 1
```

L'utilisateur 165531 est l'utilisateur `nonroot` de l'image (65532),
traduit par Podman sans droits root : chaque identifiant du conteneur est
décalé vers une plage réservée à l'utilisateur du poste (`/etc/subuid`).
Même s'il s'échappait, le processus n'aurait aucun droit sur l'hôte.

**Les limites** demandées au lancement (`--memory 64m --cpus 0.5`) sont
écrites dans les fichiers du cgroup du conteneur :

```text
memory.max = 67108864 octets (64 Mio)
cpu.max    = 50000 100000 (quota et période en µs : un demi-processeur)
```

**La taille et le démarrage** : l'image de la boutique ne contient que le
binaire et quelques fichiers de base. Celle qui sert à le compiler, avec
toute la chaîne Go, est soixante fois plus lourde ; elle ne sort jamais de la
machine de construction.

```text
localhost/boutique:dev                   16 Mo
docker.io/library/alpine:3.22             8 Mo
docker.io/library/postgres:18-alpine    307 Mo
docker.io/library/golang:1.27           913 Mo
```

```text
essai 1 : 170 ms
essai 2 : 108 ms
essai 3 : 153 ms
essai 4 : 100 ms
essai 5 : 125 ms
médiane : 125 ms (image déjà présente sur la machine)
```

Sur quatre passages du script, la médiane a varié de 125 à 146 ms, et les
essais isolés de 100 à 210 ms. Ce temps compte la création du conteneur par
Podman, le démarrage de l'API et sa première réponse. Une machine virtuelle,
elle, doit d'abord démarrer un système complet ; la démonstration ne la mesure
pas.

> [!WARNING]
> Le noyau partagé est aussi la limite du conteneur : un défaut du noyau
> concerne tous les conteneurs de la machine, et un processus root dans un
> conteneur reste root pour ce noyau. D'où l'utilisateur `nonroot` de l'image
> de la boutique, et Podman sans droits root. Pour isoler des clients qui ne
> se font pas confiance, on garde des machines virtuelles, et on y fait
> tourner des conteneurs.

## Machine virtuelle ou conteneur

| | Machine virtuelle | Conteneur |
|---|---|---|
| Ce qu'elle isole | un système complet, noyau compris | un processus : ce qu'il voit et ce qu'il consomme |
| Noyau | le sien | celui de l'hôte |
| Démarrage | celui d'un système | celui du programme (ici, environ 130 ms) |
| Taille | un système entier | l'application et ses dépendances (ici, 16 Mo) |
| Environnement décrit dans un fichier | non, sauf outillage en plus | oui, l'image se construit depuis un fichier versionné |
| Isolation | forte | bonne, mais noyau partagé |

Les deux se combinent : dans le cloud, les conteneurs tournent presque toujours
dans des machines virtuelles.

## Exercice

Sur un poste Linux avec Podman ou Docker (le labo de l'annexe C convient) :

1. Lancer [`demo.sh`](demo.sh) et comparer sa sortie à
   [`resultats.txt`](resultats.txt). Le noyau, les versions et les temps
   changeront ; les conclusions, non.
2. Lancer un conteneur qui dort : `podman run -d --name dort
   docker.io/library/alpine:3.22 sleep 600`. Le retrouver dans `ps -ef` sur
   l'hôte, puis comparer avec `podman exec dort ps`.
3. Demander plus de mémoire que la limite :
   `podman run --rm --memory 16m docker.io/library/alpine:3.22 sh -c 'head -c 64m /dev/zero | tail'`.
   Que dit le code de sortie (`echo $?`) ? Réponse : `Killed` et 137,
   soit 128 + 9 : le noyau a tué le processus par le signal 9 (`SIGKILL`),
   parce que son cgroup dépassait sa limite. Le chapitre IV.2 retrouvera ce
   cas sous le nom `OOMKilled`.
4. Nettoyer : `podman rm -f dort`.

La [page suivante](../limites/) montre ce que les conteneurs, à eux seuls,
ne règlent pas.
