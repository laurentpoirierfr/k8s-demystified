---
title: "III.7.2 L'adresse du client"
weight: 2
---

# III.7.2 L'adresse du client

## Qui frappe à la porte ?

Plusieurs réglages de Traefik reposent sur l'**adresse du client** : le frein
de la page précédente compte par adresse, une liste blanche (`ipAllowList`)
n'ouvre une route qu'à certaines adresses, et les journaux d'accès la notent
pour chaque requête. Encore faut-il que Traefik la connaisse. La page
III.3.1 a montré que ce n'est pas le cas par défaut : `X-Forwarded-For`
donnait l'adresse d'un **nœud**.

La démonstration le vérifie sur une route réservée au poste de l'exploitant
([`route.yaml`](route.yaml)) :

```yaml
spec:
  ipAllowList:
    sourceRange:
      - 192.168.56.1/32           # le poste, et lui seul
```

## La démonstration

Le script [`demo.sh`](demo.sh) installe la vitrine (`whoami`, qui renvoie la
requête reçue) dans le **labo complet**, et l'interroge du poste, avant et
après un changement du Service de Traefik. Il remet ensuite Traefik dans son
état du chapitre III.3. Sortie complète : [`resultats.txt`](resultats.txt).

```text
le poste : 192.168.56.1 ; Traefik tourne sur node01 (192.168.56.11)
```

**`externalTrafficPolicy: Cluster`**, le réglage par défaut :

```text
== 1. externalTrafficPolicy: Cluster
MetalLB annonce 192.168.56.201 depuis : node02
curl http://vitrine.lab.internal/ : la vitrine reçoit
  RemoteAddr: 10.244.196.169:59232
  X-Forwarded-For: 192.168.56.12
  X-Real-Ip: 192.168.56.12
curl http://vitrine.lab.internal/prive : 403
```

MetalLB annonce l'adresse de Traefik depuis `node02`, mais Traefik tourne sur
`node01`. `node02` reçoit donc la requête, et kube-proxy la fait suivre vers
`node01` en **remplaçant l'adresse source** par la sienne : sans cela, la
réponse de Traefik partirait directement vers le poste, qui ne la
reconnaîtrait pas. Traefik voit `192.168.56.12`, et la liste blanche
**refuse le poste lui-même** (403).

**`externalTrafficPolicy: Local`** :

```text
== 2. externalTrafficPolicy: Local
le Service : Local, healthCheckNodePort 30533
MetalLB annonce 192.168.56.201 depuis : node01
curl http://vitrine.lab.internal/ : la vitrine reçoit
  RemoteAddr: 10.244.196.169:59232
  X-Forwarded-For: 192.168.56.1
  X-Real-Ip: 192.168.56.1
curl http://vitrine.lab.internal/prive : 200
chaque nœud répond-il à la sonde de santé du Service ?
  controlplane : 503
  node01 : 200
  node02 : 503
```

En `Local`, un nœud ne fait suivre le trafic qu'à **ses propres** pods,
sans traduction. MetalLB n'annonce plus l'adresse que depuis `node01`, où
tourne Traefik ; Traefik voit l'adresse du **poste**, et `/prive` répond. Le
Service a reçu un `healthCheckNodePort` : sur chaque nœud, une sonde dit si
Traefik y tourne (200) ou non (503). MetalLB n'en a pas besoin, mais le
répartiteur d'un fournisseur de cloud l'interroge pour n'envoyer le trafic
qu'aux bons nœuds.

![En Cluster, node02 reçoit la requête et la traduit avant Traefik, qui voit .12 et refuse le poste ; en Local, node01 reçoit la requête sans traduction, et Traefik voit le poste](politique.svg)

## Ce que coûte `Local`

- **Plus de répartition entre nœuds** : un nœud ne donne le trafic qu'à
  ses propres copies de Traefik. Avec MetalLB en mode L2, comme dans le labo,
  un seul nœud reçoit de toute façon tout le trafic de l'adresse ; en
  `Local`, il ne peut plus le partager avec les copies des autres nœuds.
  Chez un fournisseur de cloud, le répartiteur envoie à chaque nœud qui
  répond 200 la même part, quel que soit son nombre de copies : on fait
  tourner Traefik sur plusieurs nœuds, souvent un par nœud (DaemonSet).
- **Un changement de nœud se sent** : si Traefik change de nœud, MetalLB
  déplace l'annonce, et les connexions ouvertes sont coupées.

L'autre façon de garder l'adresse du client est de la faire **écrire** par
celui qui la connaît : un répartiteur en amont ajoute `X-Forwarded-For`, ou
le protocole PROXY, et Traefik lui fait confiance (`forwardedHeaders.trustedIPs`,
`proxyProtocol.trustedIPs`). C'est le cas courant chez un fournisseur de
cloud.

> [!WARNING]
> Ne jamais faire confiance à un `X-Forwarded-For` venu de n'importe où :
> n'importe quel client peut l'écrire. Traefik ne le croit que de la part
> des adresses listées dans `trustedIPs`, et c'est la seule bonne façon.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. En `Local`, passer Traefik à 2 copies. Depuis quels nœuds MetalLB
   annonce-t-il l'adresse ? Et la sonde de santé, que répond-elle sur chaque
   nœud ?
3. Avec `curl -H "X-Forwarded-For: 192.168.56.1"`, en `Cluster`, le poste
   passe-t-il la liste blanche ? Pourquoi ?
