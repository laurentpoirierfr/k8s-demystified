---
title: "III.2.1 Des données qui survivent au pod"
weight: 1
---

# III.2.1 Des données qui survivent au pod

## Le problème

Depuis la partie II, PostgreSQL tourne dans un pod comme les autres, et
range ses fichiers dans son conteneur. Un conteneur a un système de fichiers à
lui : les couches de son image, en lecture seule, et par-dessus une **couche
d'écriture**, créée avec lui. Quand le conteneur s'arrête, sa couche part avec
lui ; le suivant en reçoit une neuve. Une base qui y vit ne survit donc pas à
un redémarrage.

Pour qu'elle survive, ses fichiers doivent vivre **ailleurs**, dans un
**volume** : un dossier fourni au conteneur, monté à l'endroit où PostgreSQL
écrit (`/var/lib/postgresql`). Reste à savoir combien de temps vit le volume.
Deux réponses :

- un **`emptyDir`** : un dossier vide, créé sur le nœud à l'arrivée du pod,
  détruit à son départ ;
- une **réclamation** (*PersistentVolumeClaim*, PVC) : une demande de
  stockage, que le cluster sert par un volume qui vit sans le pod. Ici, un
  dossier du serveur NFS du labo complet, accessible de chaque nœud.

```yaml
          volumeMounts:
            - name: donnees
              mountPath: /var/lib/postgresql
      volumes:
        - name: donnees
          emptyDir: {}                # ou :
        # persistentVolumeClaim:
        #   claimName: postgres
```

La réclamation elle-même tient en quelques lignes, dans
[`postgres-pvc.yaml`](postgres-pvc.yaml) :

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: postgres
  namespace: boutique
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 1Gi                # la classe par défaut du cluster choisit où
```

![Les données vivent autant que l'endroit qui les porte : la couche du conteneur, l'emptyDir du pod, ou la réclamation](volume.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique
([`boutique.yaml`](boutique.yaml)) dans le **labo complet**, trois fois, avec
trois variantes de PostgreSQL : [sans volume](postgres-sans-volume.yaml),
[avec un `emptyDir`](postgres-emptydir.yaml), [avec une
réclamation](postgres-pvc.yaml). À chaque fois, on vend deux moulins (le stock
passe de 3 à 1), puis :

1. on arrête PostgreSQL dans son conteneur, comme le ferait une panne ou un
   dépassement de mémoire : le kubelet redémarre le conteneur, dans le même
   pod ;
2. on supprime le pod, après avoir mis son nœud de côté (`kubectl cordon`,
   comme avant une maintenance) : le Deployment en crée un autre, sur un autre
   nœud.

Sortie complète : [`resultats.txt`](resultats.txt).

```text
== PostgreSQL sans-volume
deux moulins vendus (HTTP 201, 201)
  au départ                     : stock 1, 2 commande(s) (sur controlplane)
  conteneur redémarré           : base vide (sur controlplane)
  pod supprimé, recréé ailleurs : base vide (sur node01)
```

Sans volume, **un simple redémarrage du conteneur** suffit à tout perdre :
plus de tables, plus de commandes. Le pod est le même, sur le même nœud ; mais
le conteneur est neuf, et sa couche d'écriture aussi. PostgreSQL trouve un
dossier vide et crée une base vierge, sans aucune erreur.

```text
== PostgreSQL emptydir
deux moulins vendus (HTTP 201, 201)
  au départ                     : stock 1, 2 commande(s) (sur controlplane)
  conteneur redémarré           : stock 1, 2 commande(s) (sur controlplane)
  pod supprimé, recréé ailleurs : base vide (sur node01)
```

L'`emptyDir` appartient au **pod** : il survit au redémarrage du conteneur,
mais pas à la suppression du pod. Le nouveau pod, sur `node01`, reçoit un
`emptyDir` neuf, vide. Il sert aux fichiers de travail qu'on peut perdre : un
cache, des fichiers temporaires, un dossier partagé entre deux conteneurs du
même pod.

```text
== PostgreSQL pvc
deux moulins vendus (HTTP 201, 201)
  au départ                     : stock 1, 2 commande(s) (sur controlplane)
  conteneur redémarré           : stock 1, 2 commande(s) (sur controlplane)
  pod supprimé, recréé ailleurs : stock 1, 2 commande(s) (sur node01)
```

Avec une réclamation, les données survivent à tout : le nouveau pod, sur un
autre nœud, monte le même volume NFS et retrouve le stock et les commandes.

> [!WARNING]
> Le danger n'est pas de perdre une base : c'est de la perdre **sans rien
> voir**. Ni Kubernetes ni PostgreSQL ne signalent qu'une base vide a remplacé
> la bonne ; la boutique a simplement oublié ses commandes. Une base sans
> réclamation ne devrait jamais quitter un poste de développement.

## Le stockage du labo léger

Le labo léger fournit aussi une classe de stockage par défaut, mais ses
volumes sont des dossiers **d'un nœud** (`hostPath`) : un pod recréé sur un
autre nœud ne les retrouve pas. C'est pourquoi ce chapitre tourne sur le labo
complet, dont le serveur NFS est partagé par tous les nœuds ([annexe
C](../../../annexes/labo-local/)).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Avec la variante `emptyDir`, supprimer le pod **sans** mettre son nœud de
   côté. Le nouveau pod, s'il retombe sur le même nœud, retrouve-t-il les
   données ? Pourquoi ?
3. Ajouter `medium: Memory` à l'`emptyDir`. Où sont alors les fichiers de
   PostgreSQL, et que coûtent-ils au pod ?

La [page suivante](../pvc/) regarde ce qui se cache derrière la réclamation.
