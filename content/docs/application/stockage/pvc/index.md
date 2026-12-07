---
title: "III.2.2 La réclamation, le volume et la classe"
weight: 2
---

# III.2.2 La réclamation, le volume et la classe

## Trois objets, deux métiers

Derrière la réclamation de la page précédente, Kubernetes sépare deux métiers :

- l'**équipe** qui déploie la boutique dit **ce qu'il lui faut** : une
  **réclamation** (*PersistentVolumeClaim*, PVC), dans son espace de noms,
  avec une taille et un mode d'accès ;
- l'**administrateur** du cluster dit **comment on le fournit** : une
  **classe de stockage** (*StorageClass*), objet du cluster, qui nomme un
  **provisionneur**, le programme qui sait créer des volumes sur un
  stockage donné (NFS, disque du fournisseur de cloud, Ceph…).

Entre les deux, le **volume** (*PersistentVolume*, PV), objet du cluster lui
aussi : le provisionneur le crée à la demande, et Kubernetes le **lie** à la
réclamation, pour de bon. Un pod ne cite jamais le volume, seulement la
réclamation : le même manifeste tourne sur NFS dans le labo et sur les disques
d'un fournisseur de cloud en production.

![Le pod cite la réclamation ; la réclamation est liée à un volume, créé par le provisionneur de la classe, qui désigne un dossier NFS](pvc.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) crée des réclamations dans le **labo
complet**, et regarde aussi le partage NFS du côté du serveur, avec un pod qui
le monte directement ([`serveur-nfs.yaml`](serveur-nfs.yaml)). Sortie
complète : [`resultats.txt`](resultats.txt).

**Les classes du labo** :

```text
  NOM           RECUPERATION   LIAISON                EXTENSION
  nfs-dynamic   Delete         Immediate              true
  nfs-static    Retain         WaitForFirstConsumer   <none>
  nfs-storage   Delete         Immediate              <none>
  par défaut : nfs-dynamic
```

`nfs-dynamic` est la classe **par défaut** : une réclamation qui n'en nomme
aucune la reçoit. Les deux autres n'ont pas de provisionneur : leurs volumes
sont créés à l'avance, à la main (le chapitre III.6 y revient, avec la
colonne `LIAISON`).

**Une réclamation** ([`reclamation.yaml`](reclamation.yaml), 100 Mi) :

```text
réclamation catalogue : Bound en 402 ms, au volume pvc-fb95a8cd…
le volume : 100Mi, nfs-dynamic, récupération Delete
  nfs : 192.168.56.20:/exports/k8s-volumes/boutique-catalogue-pvc-…
sur le serveur NFS :
  boutique-catalogue-pvc-…
```

En moins d'une demi-seconde, le provisionneur a créé un dossier sur le
serveur, un volume qui le désigne, et Kubernetes a lié la réclamation
(`Bound`) à ce volume. C'est le **provisionnement dynamique** : personne n'a
eu à préparer de volume.

**La taille demandée** :

```text
on écrit 300 Mo dans les 100 Mi demandés :
  314572800 bytes (300.0MB) copied, 1.018059 seconds, 294.7MB/s
  300.0M	/data/gros
                           58.8G      4.7G     51.1G   8% /data
```

300 Mo sont entrés dans un volume de 100 Mi, et le pod voit tout le disque du
serveur (58,8 Go). La taille d'une réclamation est une **demande**, qui sert à
choisir ou créer un volume assez grand ; la faire respecter est l'affaire du
stockage. Un disque de fournisseur de cloud a la taille demandée ; un dossier
NFS n'a pas de limite, sauf quotas posés sur le serveur. Dans le labo, une
application peut donc remplir le disque de tous les autres.

**La réclamation supprimée**. Ce que devient le volume dépend de la
**politique de récupération** (`reclaimPolicy`) de sa classe. Avec `Delete`,
celle de `nfs-dynamic` :

```text
le volume pvc-fb95a8cd… : supprimé
sur le serveur NFS (archiveOnDelete de la classe) :
  archived-boutique-catalogue-pvc-…
```

Le volume disparaît avec la réclamation. Sur un fournisseur de cloud, le
disque aussi : les données sont perdues. Le provisionneur NFS du labo est plus
prudent : son option `archiveOnDelete` renomme le dossier au lieu de
l'effacer. Il faudra faire le ménage sur le serveur.

Avec `Retain`, dans une classe [`nfs-conserve`](conserve.yaml) créée pour
l'occasion :

```text
réclamation factures, on y écrit une facture :
  facture-0001.txt
réclamation supprimée ; le volume pvc-630d499f… : Released
même réclamation recréée : volume pvc-4bb372a0…, et son contenu :
  (vide)
```

Le volume survit, avec ses données, mais il est **libéré** (`Released`) :
il garde la trace de son ancienne réclamation et n'en servira plus aucune
autre. La réclamation recréée sous le même nom reçoit un **nouveau** volume,
vide. Retrouver l'ancien demande deux gestes manuels :

```text
pour retrouver l'ancien : on libère le volume, et on le désigne par son nom
  volume pvc-630d499f… : Available
  réclamation factures : Bound pvc-630d499f-…
  facture 0001 : 2 moulins
```

On efface la trace de l'ancienne réclamation (`spec.claimRef`) : le volume
redevient disponible (`Available`). Puis on crée une réclamation qui le
désigne par son nom (`spec.volumeName`) : la facture est là.

> [!WARNING]
> `Retain` protège contre une suppression maladroite, pas contre l'oubli :
> les volumes libérés s'accumulent, et supprimer l'objet PV ne supprime pas
> les données du serveur. Avec `Delete`, au contraire, `kubectl delete
> namespace` efface aussi les données de l'espace de noms. Dans les deux cas,
> un volume n'est pas une **sauvegarde** : la [page suivante](../statefulset/)
> en programme une.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Créer une réclamation de 100 Ti. Est-elle servie ? Que dit
   `kubectl describe pvc` ? Qu'en conclure sur NFS ?
3. Passer la réclamation `catalogue` de 100 Mi à 200 Mi avec `kubectl edit`.
   La classe le permet-elle (`allowVolumeExpansion`) ? Qu'est-ce qui change
   sur le serveur ?
