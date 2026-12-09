---
title: "III.6.1 Les fichiers d'un conteneur"
weight: 1
---

# III.6.1 Les fichiers d'un conteneur

## Des couches, et une seule racine

Une image est une pile de **couches** en lecture seule ([page
I.2.1](../../../pourquoi/docker/image/)) : le système de base, les
bibliothèques, puis l'application. Quand le kubelet démarre un conteneur,
le moteur (CRI-O dans le labo) ajoute au sommet une **couche d'écriture**,
propre à ce conteneur, et superpose le tout en une seule racine par un
système de fichiers **overlay**. Le conteneur voit `/`, `/etc`, `/tmp` comme
sur n'importe quelle machine ; chaque fichier qu'il crée ou modifie va dans
la couche d'écriture, et les couches de l'image restent intactes, partagées
par tous les conteneurs qui en sont issus.

Les **volumes** se montent ensuite par-dessus, à un chemin donné : un
`emptyDir` sur `/tmp`, une réclamation sur `/var/lib/postgresql`. À ce
chemin, le conteneur voit le volume, et plus ce que l'image y avait mis.

![La racine du conteneur : les couches de l'image en lecture seule, la couche d'écriture au-dessus, et les volumes montés par-dessus à leur chemin](couches.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) travaille dans le **labo complet**, avec un
conteneur busybox, puis avec PostgreSQL et la boutique. Sortie complète :
[`resultats.txt`](resultats.txt).

**La couche d'écriture** :

```text
== 1. La couche d'écriture
  la racine du conteneur :
    overlay / overlay
  écrire /etc/note, puis le relire :
    écrit à 17:18:43
  le conteneur s'arrête (SIGTERM au processus 1), le kubelet le relance
  même pod, redémarrages : 1 ; /etc/note :
    cat: can't open '/etc/note': No such file or directory
```

La racine est bien un `overlay`. Le fichier écrit dans `/etc` disparaît au
**redémarrage du conteneur**, dans le même pod : la couche d'écriture
appartient au conteneur, et un nouveau conteneur en reçoit une vierge. Le
chapitre III.2 l'avait vu pour la base de données entière ; c'est vrai de
chaque fichier.

## Fermer la racine : `readOnlyRootFilesystem`

Puisque la couche d'écriture est perdue au redémarrage, une application n'a
aucune raison d'y écrire. Le lui interdire a un intérêt de **sécurité** : un
attaquant qui prend la main sur le processus ne peut ni déposer un outil, ni
modifier un fichier de l'application. Le réglage est dans le
`securityContext` du conteneur ([`lecture-seule.yaml`](lecture-seule.yaml)) :

```yaml
      securityContext:
        readOnlyRootFilesystem: true   # la couche d'écriture est fermée
      volumeMounts:
        - name: tmp
          mountPath: /tmp
  volumes:
    - name: tmp
      emptyDir: {}
```

```text
== 2. readOnlyRootFilesystem
  écrire /etc/note :
    sh: can't create /etc/note: Read-only file system
  écrire /tmp/note (un emptyDir) :
    ok : -rw-r--r--
  les montages, et leur mode (ro : lecture seule, rw : lecture et écriture) :
    /tmp rw
    / ro
```

La racine est montée `ro` (lecture seule) : écrire dans `/etc` échoue. Le
volume `/tmp`, lui, reste `rw` : les volumes s'écrivent toujours, la racine
fermée ou non. C'est la méthode : fermer la racine, puis ouvrir, par des
volumes, les seuls dossiers où l'application doit écrire.

**Ce que PostgreSQL écrit hors de ses données** :

```text
== 3. PostgreSQL, racine en lecture seule
  pas prêt, 3 redémarrages
  son journal :
    chmod: /run/postgresql: Read-only file system
    FATAL:  could not create lock file
    "/run/postgresql/.s.PGSQL.5432.lock": Read-only file system
  avec deux emptyDir, /run/postgresql et /tmp :
  postgres-5765b78cc5-hd98r : prêt true, 0 redémarrage
```

Ses données sont sur la réclamation, mais PostgreSQL écrit aussi ailleurs :
un fichier de verrou et son socket Unix dans `/run/postgresql`, des fichiers
temporaires dans `/tmp`. La racine fermée, il refuse de démarrer, et le
kubelet le relance en boucle. Deux `emptyDir`
([`postgres-lecture-seule.yaml`](postgres-lecture-seule.yaml)) suffisent à
le réparer. Trouver ces dossiers est le vrai travail : le journal de
l'application les nomme, un à un.

**La boutique** :

```text
== 4. La boutique, racine en lecture seule
  boutique-7cc7c575b5-m45mm : prêt true, 0 redémarrage
  boutique-7cc7c575b5-q22vd : prêt true, 0 redémarrage
```

La boutique n'écrit rien sur son disque : son état est dans PostgreSQL, son
journal sur la sortie standard. La racine fermée ne change rien pour elle.
C'est le signe d'une application faite pour vivre dans un conteneur.

> [!TIP]
> `readOnlyRootFilesystem: true` devrait être le réglage par défaut de toute
> application maison. Le chapitre IV.4 verra comment l'exiger de tous les pods
> d'un espace de noms, avec les autres règles de sécurité.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Dans le pod `ecrit`, écrire un fichier, puis supprimer le **pod** (pas
   seulement le conteneur). Le Deployment n'existe pas : que reste-t-il ?
3. Monter un `emptyDir` sur `/etc` dans le pod `lecture-seule`. Que devient
   `/etc/passwd`, et pourquoi ?

La [page suivante](../types/) passe en revue les volumes qu'un pod peut
monter.
