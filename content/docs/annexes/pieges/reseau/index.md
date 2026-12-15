---
title: "D.3 Le réseau et le cycle de vie"
weight: 3
---

# D.3 Le réseau et le cycle de vie

Le script [`demo.sh`](demo.sh) déploie une vitrine de deux copies et trois
Services pour la joindre, [`vitrine.yaml`](vitrine.yaml), puis deux pods à
arrêter, [`arret.yaml`](arret.yaml), dans le **labo complet**. Sortie
complète : [`resultats.txt`](resultats.txt).

## « Un Service qui existe a des pods derrière lui »

Le Service `vitrine-faute` cherche `app: vitirne` au lieu de
`app: vitrine`.

```text
== 1. Une faute dans le sélecteur
$ kubectl exec -n pieges client -- wget -qO- -T 3 vitrine
vitrine
  adresses derrière vitrine-faute : []
$ kubectl exec -n pieges client -- wget -qO- -T 3 vitrine-faute
wget: can't connect to remote host (10.103.97.167): Connection refused
command terminated with exit code 1
```

Kubernetes ne vérifie pas qu'un sélecteur désigne quelque chose : le
Service est créé, il a son adresse et son nom DNS, et **personne
derrière**. La connexion est refusée (ou, selon le réseau, expire). Le
nom résout, ce qui égare la recherche du côté du DNS.

**À faire** : devant un Service qui ne répond pas, regarder d'abord ses
adresses : `kubectl get endpointslices -l
kubernetes.io/service-name=<service>` (chapitre
[II.5](../../../fondations/services/)).

## « `port` et `targetPort`, c'est pareil »

Le Service `vitrine-port` envoie vers le port 80 des pods ; la vitrine
écoute sur 8080.

```text
== 2. Le mauvais targetPort
  adresses derrière vitrine-port : [10.244.196.172 10.244.49.72 ]
$ kubectl exec -n pieges client -- wget -qO- -T 3 vitrine-port
wget: can't connect to remote host (10.107.79.121): Connection refused
command terminated with exit code 1
```

Cette fois, le Service a ses deux adresses : le sélecteur est juste. Mais
rien n'écoute sur le port 80 des pods. `port` est le port du **Service**,
`targetPort` celui du **conteneur**.

**À faire** : nommer le port dans le conteneur (`name: http`) et y
renvoyer (`targetPort: http`) : le Service suit le conteneur si son port
change.

## « Un pod supprimé revient »

```text
== 3. Un pod sans contrôleur
$ kubectl delete pod client -n pieges
pod "client" deleted from pieges namespace
$ kubectl delete pod vitrine-6846457d59-mkw2s -n pieges
pod "vitrine-6846457d59-mkw2s" deleted from pieges namespace
$ kubectl get pods -n pieges
NAME                       READY   STATUS    RESTARTS   AGE
vitrine-6846457d59-h7hxk   1/1     Running   0          31s
vitrine-6846457d59-z6dvr   1/1     Running   0          68s
  client n'est pas revenu ; la vitrine a de nouveau 2 copies
```

Un pod créé seul (`kubectl run`, un manifeste `kind: Pod`) n'a **pas de
contrôleur** : supprimé, ou perdu avec son nœud, il ne revient pas. Le pod
d'un Deployment revient, parce que son ReplicaSet en recrée un, sous un
autre nom (chapitre [II.4](../../../fondations/deployments/)).

**À faire** : jamais de pod seul pour ce qui doit durer ; un Deployment,
même d'une copie.

## « `kubectl delete` arrête le pod tout de suite »

Deux pods font la même chose, `sleep infinity & wait` ; seul `poli` traite
le signal `SIGTERM`.

```text
== 4. Un PID 1 qui ignore SIGTERM
  kubectl delete pod sourd : 32 s
  kubectl delete pod poli : 1 s
```

Pour arrêter un conteneur, Kubernetes envoie `SIGTERM`, attend
`terminationGracePeriodSeconds` (30 s par défaut), puis envoie `SIGKILL`.
Or le noyau ignore, pour le **PID 1** d'un conteneur, tout signal qu'il ne
traite pas lui-même. Le shell de `sourd` ne fait rien de `SIGTERM` : il
attend 30 s qu'on le tue. Chaque déploiement, chaque nœud vidé, coûte alors
30 s par pod, et les requêtes en cours sont coupées au lieu d'être finies.

**À faire** : que le programme soit lui-même le PID 1 (`exec` dans un
script, forme tableau de `CMD`) et traite `SIGTERM` en finissant ses
requêtes, comme la boutique (chapitre [I.2](../../../pourquoi/docker/)).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Corriger `vitrine-port` avec un port nommé, sans toucher au Deployment
   au-delà du nom du port.
3. Lancer `sourd` avec `command: ["sleep", "infinity"]` (sans shell). Le
   temps d'arrêt change-t-il ? Pourquoi ?
