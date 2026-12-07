---
title: "III.2.3 Le StatefulSet"
weight: 3
---

# III.2.3 Le StatefulSet

## Ce qu'un Deployment ne sait pas faire

Un Deployment gère des copies **interchangeables** : elles portent des noms
tirés au hasard, partagent le même modèle, et la mise à jour progressive
lance la nouvelle copie avant d'arrêter l'ancienne. Pour PostgreSQL, c'est
gênant : deux bases ne doivent jamais écrire dans les mêmes fichiers (d'où le
`strategy: Recreate` de la page III.2.1), et une base a une **identité** : la
copie principale n'est pas une copie de secours.

Le **StatefulSet** est le contrôleur des applications qui gardent un état.
Chacun de ses pods a :

- un **nom stable**, numéroté : `postgres-0`, `postgres-1`… ; un pod
  remplacé reprend le nom de celui qu'il remplace ;
- une **réclamation à lui**, créée d'après un modèle (`volumeClaimTemplates`)
  et nommée d'après lui : `donnees-postgres-0` ; le remplaçant la retrouve ;
- un **nom DNS à lui**, `postgres-0.postgres`, donné par un **Service sans
  tête** (`clusterIP: None`, [page II.5.2](../../../fondations/services/dns/)).

Il crée ses pods **dans l'ordre**, chacun attendant que le précédent soit
prêt, et les arrête dans l'ordre inverse. Le manifeste,
[`postgres.yaml`](postgres.yaml), en extraits :

```yaml
kind: Service
spec:
  clusterIP: None                 # sans tête : un nom DNS par pod
---
kind: StatefulSet
spec:
  serviceName: postgres           # le Service sans tête qui nomme les pods
  replicas: 1
  volumeClaimTemplates:           # une réclamation par pod
    - metadata:
        name: donnees
      spec:
        accessModes: [ReadWriteOnce]
        resources:
          requests:
            storage: 1Gi
```

![Un StatefulSet crée postgres-0, 1 et 2 dans l'ordre ; chacun a son nom DNS et sa réclamation, qui survivent au pod et au StatefulSet](statefulset.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique avec PostgreSQL en
StatefulSet, dans le **labo complet**, puis le malmène. Sortie complète :
[`resultats.txt`](resultats.txt).

**PostgreSQL en StatefulSet** :

```text
deux moulins vendus (HTTP 201, 201) : stock 1, 2 commande(s)
le pod et sa réclamation :
  postgres-0   10.244.140.121   node02
  donnees-postgres-0   Bound
noms DNS, vus du client :
  postgres            -> 10.244.140.121
  postgres-0.postgres -> 10.244.140.121
```

Le Service sans tête n'a pas d'adresse à lui : son nom donne directement
celles des pods, et chaque pod a en plus son propre nom.

**Trois copies** (`kubectl scale statefulset postgres --replicas=3`) :

```text
  postgres-1 : créé à +1 s, prêt à +24 s
  postgres-2 : créé à +24 s, prêt à +37 s
```

`postgres-2` n'est créé qu'une fois `postgres-1` prêt : une base qui en
rejoint une autre peut compter sur elle. Mais que contiennent-elles ?

```text
  postgres -> 10.244.140.121 10.244.196.153 10.244.49.120
le stock vu par chaque copie :
  postgres-0 : 1
  postgres-1 : pas de table produit
  postgres-2 : pas de table produit
```

**Trois copies, trois bases indépendantes**, dont deux vides. Le StatefulSet
donne à chaque pod un nom et un disque ; il ne sait rien de PostgreSQL, et ne
réplique rien. Pire : la boutique se connecte au nom `postgres`, qui donne
maintenant trois adresses ; chaque nouvelle connexion peut tomber sur une base
vide. Une base répliquée demande un **opérateur**, un programme qui connaît
PostgreSQL et configure la réplication (CloudNativePG, par exemple) : il
s'appuie sur des StatefulSets, ou sur des pods qu'il gère lui-même.

**postgres-1 supprimé** :

```text
  avant : postgres-1, IP 10.244.49.120
  après : postgres-1, IP 10.244.49.71, réclamation donnees-postgres-1
  postgres-1.postgres -> 10.244.49.71
```

Le remplaçant reprend le nom, la réclamation et le nom DNS ; seule son
adresse IP change, et le DNS la suit.

**Retour à une copie, puis plus de StatefulSet** :

```text
StatefulSet supprimé ; les réclamations :
  donnees-postgres-0   Bound
  donnees-postgres-1   Bound
  donnees-postgres-2   Bound
StatefulSet recréé : postgres-0, stock 1, 2 commande(s)
```

Ni la réduction à une copie, ni la suppression du StatefulSet ne touchent aux
réclamations : c'est le comportement par défaut, pour ne jamais perdre une
base par un `kubectl delete` de trop. Le StatefulSet recréé retrouve
`donnees-postgres-0`, et la base. Les deux autres réclamations restent
jusqu'à ce qu'on les supprime à la main (ou qu'on règle
`persistentVolumeClaimRetentionPolicy`).

## Une sauvegarde programmée

Un volume, même NFS, n'est pas une sauvegarde : une erreur de manipulation,
un `DROP TABLE` ou un `kubectl delete namespace` l'emportent avec lui. Pour
les tâches qui doivent **se terminer**, Kubernetes a deux contrôleurs : le
**Job** lance un pod jusqu'à ce qu'il réussisse, le **CronJob** crée un Job à
heure fixe. [`sauvegarde.yaml`](sauvegarde.yaml) sauvegarde la base chaque
nuit dans une réclamation à part :

```yaml
kind: CronJob
spec:
  schedule: "0 3 * * *"           # chaque nuit à 3 h
  concurrencyPolicy: Forbid       # jamais deux sauvegardes à la fois
  jobTemplate:
    spec:
      backoffLimit: 2             # deux nouvelles tentatives en cas d'échec
      template:
        spec:
          restartPolicy: OnFailure
          containers:
            - name: pg-dump
              image: docker.io/library/postgres:18-alpine
              command:
                - sh
                - -c
                - pg_dump -h postgres-0.postgres -U postgres
                  -f /sauvegardes/boutique-$(date +%Y%m%d-%H%M%S).sql
```

Elle vise `postgres-0.postgres`, le nom stable de la copie principale, et non
`postgres`, qui pourrait tomber sur n'importe laquelle. On la déclenche sans
attendre la nuit, avec `kubectl create job --from=cronjob/sauvegarde
maintenant` :

```text
CronJob : 0 3 * * *, déclenché une fois à la main
Job maintenant : terminé en 6 s
dans le volume sauvegardes :
  boutique-AAAAMMJJ-HHMMSS.sql
  lignes : 111
  1	Moulin à café	4990	1
```

Le fichier contient le catalogue, et le moulin avec son stock à 1. Il reste
sur le même serveur NFS que la base : une vraie sauvegarde part ailleurs (un
stockage objet, un autre site). Le chapitre III.6 reviendra sur les
instantanés de volumes.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Avec trois copies, lancer quelques commandes sur la boutique, puis compter
   les commandes dans chaque copie. Que voient les clients ?
3. Restaurer la sauvegarde dans une base vide : un Job qui lance `psql -f`
   sur le fichier. Que faut-il faire de la boutique pendant ce temps ?

## Ce qu'il faut retenir du chapitre

- **Un conteneur n'a pas de mémoire.** Sans volume, ses fichiers partent avec
  lui, au premier redémarrage, sans aucune erreur.
- **Un volume vit autant que ce qui le porte.** Un `emptyDir`, autant que le
  pod ; une réclamation, jusqu'à ce qu'on la supprime.
- **La réclamation dit ce qu'il faut, la classe comment le fournir.** Le
  provisionneur crée le volume à la demande ; la taille demandée n'est
  respectée que si le stockage la fait respecter.
- **La politique de récupération décide du sort des données.** `Delete` les
  supprime avec la réclamation ; `Retain` les garde, et laisse le ménage et la
  récupération à la main.
- **Le StatefulSet donne un nom, un disque et un ordre, pas une réplication.**
  Plusieurs copies font plusieurs bases ; une base répliquée demande un
  opérateur.
- **Un volume n'est pas une sauvegarde.** Un CronJob la programme ; elle doit
  partir ailleurs.
