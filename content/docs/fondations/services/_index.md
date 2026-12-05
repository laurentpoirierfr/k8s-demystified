---
title: "II.5 Services et réseau"
bookCollapseSection: true
weight: 5
---

# Chapitre II.5 — Services et réseau

Un pod a sa propre adresse IP, mais elle ne dure pas : le pod qui la porte peut
être remplacé à tout moment ([chapitre II.4](../deployments/)). Pour que les
pods se trouvent entre eux, Kubernetes leur donne un intermédiaire stable, le
**Service** : une adresse et un nom qui ne changent pas, derrière lesquels les
copies vont et viennent. Ce chapitre ouvre le Service, son nom dans le DNS du
cluster, et ce que fait chaque nœud pour qu'un paquet adressé au Service
arrive à un pod.

## Le fil rouge : la boutique trouve sa base, le back-office trouve la boutique

La boutique tourne en trois copies, et appelle sa base PostgreSQL par le nom
`postgres`. Le back-office, dans un autre espace de noms, doit appeler la
boutique. Aucun des deux ne connaît d'adresse de pod, et c'est voulu.

| Situation | Ce qu'il faut savoir |
|---|---|
| Les copies de la boutique sont remplacées | qui garde l'adresse, et qui tient la liste des copies |
| La base tombe en panne | ce que devient une copie qui n'est plus prête |
| Le back-office appelle la boutique | quel nom employer, d'un espace de noms à l'autre |
| La boutique appelle un service de paiement externe | ce que coûte un nom de domaine dans un pod |
| Un pod s'arrête | combien de temps les nœuds mettent à l'oublier |

Résultats clés des démonstrations, dans le labo léger :

| Mesure | Résultat |
|---|---|
| Trois pods remplacés | trois nouvelles adresses ; celle du Service n'a pas changé |
| De 3 à 5 copies | 5 adresses prêtes dans la liste du Service en 0,6 s |
| Base en panne | toutes les adresses passent à `ready=false` en 1,9 s ; 20 appels sur 20 échouent |
| Un nom externe (`www.example.com`) | 12 requêtes DNS ; avec un point final, 2 |
| Un pod qui s'arrête | retiré de la liste en 60 à 80 ms, des règles des trois nœuds 20 à 50 ms plus tard |
| 300 appels au Service | 92, 101 et 107 par copie : au hasard, à chaque connexion |

## Plan du chapitre

1. [Le Service, une adresse stable](adresse/) : l'adresse du Service, la
   liste de ses pods, et ce qui fait entrer ou sortir un pod de la liste.
2. [Le DNS du cluster](dns/) : les noms d'un Service, d'un espace de noms à
   l'autre, et le prix caché d'un nom externe.
3. [De l'adresse du Service au pod](kube-proxy/) : les règles que kube-proxy
   pose sur chaque nœud, leur délai, et les types de Service.
