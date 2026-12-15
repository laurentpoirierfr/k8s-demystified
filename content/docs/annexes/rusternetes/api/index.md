---
title: "E.1 La même API, une autre implémentation"
weight: 1
---

# E.1 La même API, une autre implémentation

## Un contrat, pas un programme

Le chapitre [II.1](../../../fondations/architecture/) a décrit un cluster
par ses composants : serveur d'API, etcd, planificateur, contrôleurs,
kubelet. Ce sont des **rôles**, définis par ce qu'ils lisent et écrivent
dans l'API, pas des programmes imposés. Le contrat est public : les
groupes et versions d'API, le format de chaque objet, le comportement
attendu (un Deployment garde ses copies, un Service répartit, un pod qui
ne répond plus à sa sonde est relancé). La CNCF le vérifie par une suite
de **tests de conformité** ; un produit qui les passe peut se dire
« Kubernetes certifié ».

![Le même kubectl et les mêmes manifestes parlent au contrat de l'API ; Kubernetes en Go et rusternetes en Rust l'implémentent chacun à leur façon](contrat.svg)

rusternetes réécrit tous ces rôles en Rust, dans un seul programme : le
serveur d'API (Axum), un planificateur, 31 boucles de contrôle, un kubelet
qui crée les conteneurs par l'API de Docker, un kube-proxy à iptables, un
DNS, et SQLite à la place d'etcd.

## La démonstration

Le script [`demo.sh`](demo.sh) parle aux deux clusters avec le même
`kubectl`, puis applique la boutique du chapitre
[III.5](../../../application/ressources/) à rusternetes, **sans changer un
caractère**. Sortie complète : [`resultats.txt`](resultats.txt).

```text
== 1. Deux serveurs d'API
  labo complet  version v1.37.3              3 nœud(s), 268 types d'objets
  rusternetes   version v1.37.2              1 nœud(s),  71 types d'objets
```

Le serveur d'API de rusternetes se présente comme un Kubernetes 1.37.2,
avec un seul nœud, `node-1` : le processus lui-même. Il connaît moins de
types d'objets que le labo complet, qui ajoute ceux de ses outils par des
CRD (annexe [A.1](../../glossaire/cluster/)).

```text
== 2. La boutique, telle quelle
$ kubectl apply -f ressources/boutique.yaml -f \
    stockage/volume/postgres-pvc.yaml
namespace/boutique created
secret/postgres created
deployment.apps/boutique created
service/boutique created
pod/client created
persistentvolumeclaim/postgres created
deployment.apps/postgres created
service/postgres created
  prête en 7 s
$ kubectl exec -n boutique client -- curl -s boutique/produits/1
{"id":1,"nom":"Moulin à café","prix_centimes":4990,"stock":3}
  20 requêtes : 20 × 200 
```

Les manifestes de la boutique, écrits pour le labo, passent tels quels :
Namespace, Secret, Deployment, Service, PersistentVolumeClaim. La
StorageClass par défaut de rusternetes (`standard`) fournit le volume de
PostgreSQL dans un dossier de la VM.

```text
== 3. Remplacer, mettre à jour, revenir en arrière
$ kubectl delete pod boutique-a2c21452-165d2 -n boutique
pod "boutique-a2c21452-165d2" deleted from boutique namespace
  copies après la suppression : 2
$ kubectl set env deploy/boutique -n boutique NIVEAU_JOURNAL=debug
deployment.apps/boutique env updated
$ kubectl rollout status deploy/boutique -n boutique --timeout=180s | \
    tail -1
deployment "boutique" successfully rolled out
$ kubectl rollout undo deploy/boutique -n boutique
Warning: resource deployments/boutique was previously managed with 'kubectl
apply'. Rolling back will not update the
$ kubectl rollout status deploy/boutique -n boutique --timeout=180s | \
    tail -1
deployment "boutique" successfully rolled out
  révisions : 2 3 
```

Les comportements attendus sont là : le ReplicaSet remplace la copie
supprimée, une modification crée une révision, `rollout undo` y revient
(la révision 1 devient la 3, comme dans Kubernetes). Rien de tout cela
n'est écrit dans kubectl : c'est l'implémentation qui le fait, et c'est ce
que vérifient les tests de conformité. Pas tout, pourtant : la sonde
liveness ne relance pas une copie bloquée (annexe [E.3](../ecarts/)).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Appliquer à rusternetes la recette Kustomize du chapitre
   [V.1](../../../industrialisation/helm-kustomize/)
   (`kubectl apply -k`). Que faut-il changer ?
3. Installer le chart Helm de la boutique (chapitre V.1) dans rusternetes.
   Où Helm garde-t-il sa release ?
