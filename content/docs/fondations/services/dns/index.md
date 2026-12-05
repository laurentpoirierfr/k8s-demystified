---
title: "II.5.2 Le DNS du cluster"
weight: 2
---

# II.5.2 Le DNS du cluster

## Un nom pour chaque Service

Le cluster a son propre serveur DNS, **CoreDNS**, qui tourne dans des pods de
l'espace de noms `kube-system`, derrière un Service nommé `kube-dns`. Il
connaît tous les Services, et leur donne à chacun un nom complet :

![Le nom complet d'un Service : nom, espace de noms, svc, domaine du cluster ; un nom externe de moins de cinq points est d'abord essayé avec chaque domaine de recherche](dns.svg)

Le kubelet configure chaque pod pour s'en servir, en écrivant son
`/etc/resolv.conf` : le serveur à interroger, et une liste de **domaines de
recherche** à essayer après un nom court. C'est cette liste qui permet
d'écrire `postgres` au lieu de `postgres.boutique.svc.cluster.local`, comme le
fait la boutique (variable `PGHOST` du [manifeste](../adresse/boutique.yaml)).

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique, un Service sans tête
([`sans-tete.yaml`](sans-tete.yaml)), et un second pod client dans un espace
de noms `back-office`. Sortie complète : [`resultats.txt`](resultats.txt).

**Le `resolv.conf` d'un pod** :

```text
  search boutique.svc.cluster.local svc.cluster.local cluster.local
  dns.podman home
  nameserver 10.96.0.10
  options ndots:5
adresse du Service kube-dns : 10.96.0.10
```

Le serveur DNS est l'adresse du Service `kube-dns` : le DNS du cluster est
lui-même un Service comme un autre. Les domaines de recherche commencent par
celui de l'espace de noms du pod (`boutique.svc.cluster.local`) ; les deux
derniers, `dns.podman` et `home`, viennent du nœud, qui les tient de la
machine du labo. Reste `ndots:5`, dont on reparle plus bas.

**Les noms d'un Service** :

```text
  DEPUIS       NOM                                       ADRESSE
  boutique     boutique                               -> 10.111.10.74
  boutique     boutique.boutique                      -> 10.111.10.74
  boutique     boutique.boutique.svc.cluster.local    -> 10.111.10.74
  boutique     postgres                               -> 10.110.153.36
  back-office  boutique                               -> introuvable
  back-office  boutique.boutique                      -> 10.111.10.74
  back-office  postgres.boutique                      -> 10.110.153.36
depuis back-office, http://boutique.boutique:8080/ : 200
```

Le nom court `boutique` ne marche que depuis l'espace de noms `boutique` :
depuis `back-office`, le premier domaine de recherche est
`back-office.svc.cluster.local`, où il n'y a pas de Service `boutique`. Il
faut alors écrire `boutique.boutique`, le Service suivi de son espace de noms.
Et rien n'empêche le back-office d'appeler la boutique : un espace de noms
range les objets, il **n'isole pas le réseau**. Les règles réseau
(`NetworkPolicy`) viendront au chapitre IV.4.

**Un Service sans tête** : avec `clusterIP: None`, le Service n'a pas
d'adresse virtuelle, et le DNS répond directement avec les adresses des pods.

```text
  boutique-pods   None
  le DNS répond :
    10.244.1.53
    10.244.1.54
    10.244.2.105
  les pods :
    10.244.1.53
    10.244.1.54
    10.244.2.105
```

C'est utile quand le client doit choisir lui-même son pod, ou les connaître
tous : une base de données en grappe dont chaque membre parle aux autres, un
client qui répartit lui-même sa charge. C'est aussi lui qui donne un nom
stable à chaque pod d'un **StatefulSet** ; on y reviendra avec le stockage de
PostgreSQL (chapitre III.2).

**Ce que coûte un nom externe** : la boutique appelle un service de paiement
sur Internet. Le CoreDNS du labo journalise chaque requête reçue ; on relit
celles du pod client.

```text
curl http://www.example.com:9/ : 12 requêtes
  AAAA  www.example.com.boutique.svc.cluster.local.          NXDOMAIN
  A     www.example.com.boutique.svc.cluster.local.          NXDOMAIN
  AAAA  www.example.com.svc.cluster.local.                   NXDOMAIN
  A     www.example.com.svc.cluster.local.                   NXDOMAIN
  A     www.example.com.cluster.local.                       NXDOMAIN
  AAAA  www.example.com.cluster.local.                       NXDOMAIN
  AAAA  www.example.com.dns.podman.                          NXDOMAIN
  A     www.example.com.dns.podman.                          NXDOMAIN
  A     www.example.com.home.                                NXDOMAIN
  AAAA  www.example.com.home.                                NXDOMAIN
  A     www.example.com.                                     NOERROR
  AAAA  www.example.com.                                     NOERROR
curl http://www.example.com.:9/ : 2 requêtes
  AAAA  www.example.com.                                     NOERROR
  A     www.example.com.                                     NOERROR
```

`ndots:5` veut dire : un nom qui compte **moins de cinq points** est d'abord
essayé avec chaque domaine de recherche, et seulement ensuite tel quel.
`www.example.com` n'en a que deux : la bibliothèque C du pod demande cinq noms
qui n'existent pas avant le bon, chacun en IPv4 (`A`) et en IPv6 (`AAAA`).
Douze requêtes au lieu de deux, **à chaque résolution** : la bibliothèque C
de ce pod (musl, celle d'Alpine) ne garde rien en cache, et CoreDNS doit
répondre à toutes, même s'il garde lui-même ses réponses 30 s. Le **point final** (`www.example.com.`) dit que le nom est complet :
plus de recherche.

> [!TIP]
> Pour une application qui appelle beaucoup de noms externes : écrire ces noms
> avec un point final dans sa configuration, ou baisser `ndots` pour ce pod
> (`spec.dnsConfig.options`). Les noms internes, eux, gagnent à être écrits en
> entier (`postgres.boutique.svc.cluster.local.`) quand on les veut sans
> détour.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Depuis le pod `client`, résoudre `kubernetes.default` : quel Service est-ce,
   et pourquoi existe-t-il dans tout cluster ?
3. Ajouter au pod `client` un `dnsConfig` avec `options: [{name: ndots, value:
   "1"}]` (il faut recréer le pod). Combien de requêtes coûte alors
   `www.example.com` ? Et le nom court `boutique` marche-t-il encore ?

La [page suivante](../kube-proxy/) suit le paquet, de l'adresse du Service au
pod.
