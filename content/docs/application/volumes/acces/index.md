---
title: "III.6.3 Droits et modes d'accès"
weight: 3
---

# III.6.3 Droits et modes d'accès

## À qui appartiennent les fichiers d'un volume ?

Une image bien faite ne tourne pas en `root` : la boutique tourne sous
l'utilisateur 65532 (`nonroot`, page I.2.1), et un pod peut l'imposer par
son `securityContext` (`runAsUser`, `runAsGroup`). Mais alors, les fichiers
d'un volume doivent être lisibles par cet utilisateur. Or le kubelet crée les
fichiers d'un Secret ou d'une ConfigMap en `root`, et un serveur NFS a ses
propres propriétaires.

`fsGroup` règle la question pour les volumes que le kubelet sait modifier :
il donne leurs fichiers au **groupe** indiqué, et ajoute ce groupe aux
processus du pod ([`droits.yaml`](droits.yaml)) :

```yaml
spec:
  securityContext:
    runAsUser: 1000
    runAsGroup: 1000
    fsGroup: 2000                 # les volumes appartiennent au groupe 2000
```

## La démonstration

Le script [`demo.sh`](demo.sh) travaille dans le **labo complet**, avec des
conteneurs busybox et le stockage NFS du labo. Sortie complète :
[`resultats.txt`](resultats.txt).

**Un Secret monté (mode `0440`), lu par l'utilisateur 1000** :

```text
== 1. Lire un Secret monté, sous l'utilisateur 1000
  sans-groupe : uid=1000(1000) gid=1000(1000) groups=1000(1000)
    -r--r----- propriétaire 0 groupe 0
    cat: can't open '/secret/password': Permission denied
  avec-groupe : uid=1000(1000) gid=1000(1000) groups=1000(1000),2000
    -r--r----- propriétaire 0 groupe 2000
    lecture : ok
  le volume NFS, avec fsGroup 2000 :
    drwxrwxrwx propriétaire 0 groupe 0
    fichier créé : -rw-r--r-- propriétaire 1000 groupe 1000
```

Sans `fsGroup`, le fichier appartient à `root` (0) et à son groupe : ni
l'utilisateur 1000 ni son groupe 1000 ne peuvent le lire, « Permission
denied ». Avec `fsGroup: 2000`, le kubelet a donné le fichier au groupe
2000, que le processus a reçu en plus : la lecture passe. Le mode `0440`
(lecture pour le propriétaire et le groupe, rien pour les autres) reste
strict.

Le volume **NFS**, lui, n'a pas changé de groupe : le kubelet n'applique pas
`fsGroup` à un volume NFS (il devrait parcourir et modifier des fichiers
partagés, sur un serveur qu'il ne gère pas). Le dossier créé par le
provisionneur est ouvert à tous (`drwxrwxrwx`), et chaque fichier y garde
l'utilisateur et le groupe qui l'ont créé. Sur un autre stockage, les droits
du serveur s'appliquent : c'est au provisionneur, ou à l'administrateur du
stockage, de les régler.

> [!NOTE]
> Sur un gros volume, appliquer `fsGroup` à chaque montage prend du temps :
> le kubelet parcourt tous les fichiers. `fsGroupChangePolicy:
> OnRootMismatch` ne le fait que si la racine du volume n'a pas déjà le bon
> groupe.

## Les modes d'accès

Une réclamation déclare comment elle sera montée (`accessModes`). Ce sont
des **promesses** demandées au stockage, que tout le monde ne fait pas
respecter de la même façon :

![Les quatre modes d'accès : ReadWriteOnce (un nœud), ReadWriteOncePod (un pod, vérifié par le planificateur), ReadOnlyMany et ReadWriteMany](modes.svg)

**`ReadWriteOnce`, deux pods sur deux nœuds** ([`modes.yaml`](modes.yaml)) :

```text
== 2. ReadWriteOnce, deux pods sur deux nœuds
  POD   NOEUD    ETAT
  a     node01   Running
  b     node02   Running
  b lit ce que a a écrit : écrit par a
```

`ReadWriteOnce` promet un **nœud** à la fois. Pourtant, deux pods sur deux
nœuds ont monté la même réclamation, et l'un lit ce que l'autre écrit. Ce
mode n'est imposé que par les pilotes qui **attachent** un disque à un nœud
(un disque de cloud ne peut être branché qu'à une machine) ; NFS n'attache
rien, et ne l'impose pas. Pour PostgreSQL, deux serveurs sur les mêmes
fichiers corrompraient la base : c'est pourquoi son Deployment est en
stratégie `Recreate` (chapitre III.2), et pourquoi un StatefulSet est plus
sûr.

**`ReadWriteOncePod`, deux pods** :

```text
== 3. ReadWriteOncePod, deux pods
  POD   NOEUD    ETAT
  c     node01   Running
  d     <none>   Pending
    FailedScheduling: 0/3 nodes are available: 1 node(s) unavailable due to
    PersistentVolumeClaim with ReadWriteOncePod access mode already in-use by
    another pod, 2 node(s) didn't match Pod's node affinity/selector.
    preemption: 0/3 nodes are available: 1 No preemption victims found for
    incoming pod, 2 Preemption is not helpful for scheduling.
```

`ReadWriteOncePod` promet un seul **pod**, et c'est le **planificateur** qui
le fait respecter : le second pod reste `Pending`, tant que le premier tient
la réclamation. Pour une base de données qui ne doit jamais avoir deux
serveurs, c'est le mode à demander.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Dans `sans-groupe`, remplacer `defaultMode: 0440` par `0444`. La lecture
   passe-t-elle ? Qu'a-t-on perdu ?
3. Passer la réclamation de PostgreSQL (chapitre III.2) en
   `ReadWriteOncePod`, puis lancer un `kubectl rollout restart` avec une
   stratégie `RollingUpdate`. Que devient la nouvelle copie ?

## Ce qu'il faut retenir du chapitre

- **Une racine, des couches** : les couches de l'image en lecture seule, une
  couche d'écriture perdue au redémarrage du conteneur, et des volumes montés
  par-dessus (III.6.1).
- **Fermer la racine** (`readOnlyRootFilesystem`), puis ouvrir par des
  `emptyDir` les seuls dossiers où l'application écrit : PostgreSQL a besoin
  de `/run/postgresql` et `/tmp`, la boutique de rien.
- **Un volume se choisit par sa durée de vie** : le conteneur (couche
  d'écriture), le pod (`emptyDir`), l'objet de l'API (ConfigMap, Secret,
  projeté), au-delà du pod (réclamation) (III.6.2).
- **Un `emptyDir` en mémoire compte dans la limite** : 80 Mi écrits sous une
  limite de 64 Mi ont tué le conteneur, et les données sont restées.
- **`hostPath` donne le nœud** : sur `controlplane`, les clés
  d'administrateur du cluster. Réservé aux outils du cluster.
- **`fsGroup` donne les volumes au groupe du pod**, sauf ceux que le kubelet
  ne gère pas, comme NFS (III.6.3).
- **`ReadWriteOnce` promet un nœud, pas un pod**, et NFS ne l'impose même
  pas ; `ReadWriteOncePod`, vérifié par le planificateur, garantit un seul
  pod.

Le chapitre III.7 regarde Traefik en détail : ses routes, ses middlewares,
ses certificats, et le TLS mutuel.
