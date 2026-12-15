---
title: "V.8.3 Propriétaires, droits et finaliseur"
weight: 3
---

# V.8.3 Propriétaires, droits et finaliseur

## Ce qu'un opérateur doit encore régler

La boucle de la page précédente crée et corrige. Il reste ce qu'un
programme qui tourne dans la grappe, pour longtemps, doit régler :

- **qui possède quoi** : supprimer une Boutique doit supprimer ses objets ;
- **ce qu'il a le droit de faire** : son compte de service ne doit pouvoir
  que ce dont il a besoin ;
- **plusieurs copies** : pour survivre à la perte d'un nœud, sans que deux
  copies agissent en même temps ;
- **la suppression** : faire son ménage avant que la Boutique disparaisse.

## La démonstration

Le script [`demo.sh`](demo.sh) déploie l'opérateur et une Boutique dans le
**labo complet**, puis passe ces quatre points en revue. Sortie complète :
[`resultats.txt`](resultats.txt).

```text
== 1. Les propriétaires
$ kubectl -n boutique get deployment boutique -o \
    jsonpath='{.metadata.ownerReferences}' | python3 -m json.tool
[
    {
        "apiVersion": "demystified.laurentpoirierfr.github.io/v1alpha1",
        "blockOwnerDeletion": true,
        "controller": true,
        "kind": "Boutique",
        "name": "boutique",
        "uid": "d5994156-c3d2-487c-995f-4851e817f000"
    }
]
```

**Les propriétaires.** `SetControllerReference` (page précédente) a posé
une `ownerReference` sur chaque objet créé : le Deployment appartient à la
Boutique. Deux conséquences. Le **ramasse-miettes** de Kubernetes
(*garbage collector*) supprime les objets dont le propriétaire a disparu :
l'opérateur n'a pas de code de suppression à écrire. Et `Owns()` dans
`SetupWithManager` réveille la boucle quand un objet possédé change : c'est
ce qui défaisait la dérive en 78 ms.

```text
== 2. Les droits
  update boutiques           yes
  update boutiques/status    yes
  create deployments         yes
  delete deployments         no
  get secrets                no
  create pods                no
```

**Les droits.** Le compte de l'opérateur peut lire et modifier les
Boutiques et leur statut, créer des Deployments ; il ne peut **ni lire les
Secrets** (il ne fait que citer leur nom dans le Deployment : c'est le pod
de la boutique qui les lit), **ni créer de pods**, **ni supprimer** de
Deployments (le ramasse-miettes s'en charge). Ces droits ne sont pas écrits
à la main : un marqueur par ressource, au-dessus de `Reconcile`,

```go
// +kubebuilder:rbac:groups=apps,resources=deployments,verbs=get;…;patch
```

devient une règle du ClusterRole généré par `controller-gen`
([`role.yaml`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/exemples/operateur/config/rbac/role.yaml)) :

```yaml
- apiGroups:
  - apps
  resources:
  - deployments
  verbs:
  - create
  - get
  - list
  - patch
  - update
  - watch
```
Le droit est déclaré à côté du code qui s'en sert ; un droit oublié se voit
au premier essai (`forbidden` dans le journal), un droit en trop se voit à
la relecture.

```text
== 3. Deux copies, un chef
$ kubectl -n boutique-operateur get pods
NAME                                  READY   STATUS    RESTARTS   AGE
boutique-operateur-6979599cc5-6m9bn   1/1     Running   0          14s
boutique-operateur-6979599cc5-n2vtc   1/1     Running   0          14s
  le chef : boutique-operateur-6979599cc5-n2vtc
  le bail (Lease) boutique-operateur.demystified.laurentpoirierfr.github.io
  détenu par boutique-operateur-6979599cc5-n2vtc
  pour 15 s, renouvelé à 2026-12-15T17:54:44.968898Z
$ kubectl -n boutique-operateur delete pod \
    boutique-operateur-6979599cc5-n2vtc --wait=false | fold -s -w 76 | sed \
    's/ *$//'
pod "boutique-operateur-6979599cc5-n2vtc" deleted from boutique-operateur
namespace
  nouveau chef en 18 s : boutique-operateur-6979599cc5-v597n
  dérive (4 copies) défaite par le nouveau chef :
  Deployment boutique : updated
```

**Deux copies, un chef.** L'opérateur tourne en deux copies, mais une seule
agit : celle qui tient le **bail**, un objet `Lease` qu'elle renouvelle
toutes les deux secondes (élection du chef, *leader election*, une option
du gestionnaire de controller-runtime). Le chef supprimé, une autre copie
prend le bail, ici la remplaçante, et défait la dérive suivante. Il a
fallu **18 secondes** (16 lors d'un premier essai) : le chef arrêté ne
rend pas son bail, les autres attendent qu'il expire (`leaseDurationSeconds`,
15 s). L'option `LeaderElectionReleaseOnCancel` du gestionnaire le rend à
l'arrêt, et ramène la relève à une ou deux secondes ; elle n'est sûre que
si le programme s'arrête vraiment dès qu'il rend le bail.

Pendant ces secondes, personne ne réconcilie : la boutique sert toujours
(ses pods ne dépendent pas de l'opérateur), mais une dérive attend. Un
opérateur n'est pas sur le chemin des requêtes ; c'est ce qui rend une
coupure courte acceptable.

![La suppression d'une Boutique : date de suppression, ménage de l'opérateur, retrait du finaliseur, puis suppression en cascade par le ramasse-miettes](suppression.svg)

```text
== 4. Le finaliseur
$ kubectl -n boutique get boutique boutique -o \
    jsonpath='{.metadata.finalizers}'
["demystified.laurentpoirierfr.github.io/menage"]
$ kubectl -n boutique-operateur scale deployment/boutique-operateur \
    --replicas=0
deployment.apps/boutique-operateur scaled
$ kubectl -n boutique delete boutique boutique --wait=false | fold -s -w \
    76 | sed 's/ *$//'
boutique.demystified.laurentpoirierfr.github.io "boutique" deleted from
boutique namespace
  10 s plus tard :
  suppression demandée à 2026-12-15T17:55:05Z
  finaliseurs : ["demystified.laurentpoirierfr.github.io/menage"]
  configmap/boutique-reglages 43s
  deployment.apps/boutique 43s
  service/boutique 43s
$ kubectl -n boutique-operateur scale deployment/boutique-operateur \
    --replicas=1
deployment.apps/boutique-operateur scaled
  Boutique partie 19 s après le retour de l'opérateur
  et ses objets, 19 s après (ramasse-miettes) :
  configmap/boutique-reglages : absent
  deployment.apps/boutique : absent
  service/boutique : absent
```

**Le finaliseur.** La Boutique porte un **finaliseur**, un nom dans
`metadata.finalizers`, posé par l'opérateur à la première réconciliation.
Tant qu'il est là, `kubectl delete` ne supprime pas : le serveur pose une
date (`deletionTimestamp`) et attend. L'opérateur voit cette date, fait son
ménage (ici un événement ; dans un vrai opérateur, ce qui vit hors de la
grappe : une base dans le cloud, une entrée DNS, une sauvegarde à
prendre), puis retire le finaliseur ; alors seulement la Boutique part, et
ses objets avec elle.

L'opérateur arrêté, la Boutique est restée **en suppression**, avec tous
ses objets ; revenu, il l'a laissée partir en 19 s (18 et 20 lors
d'autres essais), le temps de démarrer et de prendre le bail laissé par
l'ancien chef. D'où une règle d'exploitation : **on ne désinstalle pas un
opérateur qui a encore des ressources** ; on supprime d'abord les
Boutiques, puis l'opérateur et sa CRD (c'est l'ordre de `efface`, dans
[`commun.sh`](../commun.sh)). Dans l'autre ordre, les Boutiques restent
bloquées, et il faut retirer leurs finaliseurs à la main.

> [!TIP]
> Un finaliseur n'est utile que s'il y a un ménage à faire **hors de la
> grappe**. Pour des objets de Kubernetes, les `ownerReferences` suffisent.
> Celui de la boutique est là pour la démonstration.

## Écrire un opérateur, ou pas

Un opérateur est du code à maintenir, à tester, à faire évoluer avec
Kubernetes. Il se justifie quand l'application a un **savoir-faire
d'exploitation** qui ne tient pas dans un chart : une base de données
(basculer le primaire, sauvegarder, monter de version), un système qui se
partitionne, une ressource externe à créer et à détruire. Pour déployer
quatre objets, Helm (V.1) et un outil GitOps (V.3, V.7) suffisent : la
boutique n'aurait pas besoin d'un opérateur en production.

Avant d'en écrire un, chercher s'il existe : [OperatorHub](https://operatorhub.io/)
en recense plusieurs centaines (CloudNativePG pour PostgreSQL,
cert-manager, Strimzi pour Kafka). Pour en écrire un, partir de
[Kubebuilder](https://book.kubebuilder.io/) ou de l'Operator SDK, qui
génèrent le squelette, les marqueurs et les tests ; l'opérateur de ce
chapitre en reprend les conventions, sans le squelette, pour rester
court.

## Ce qu'il faut retenir du chapitre

- **Un opérateur = une CRD + un contrôleur** : la CRD apprend un mot à
  Kubernetes, le contrôleur le traduit en objets ; une CRD seule ne fait
  rien (V.8.1).
- **Le serveur d'API valide** les ressources personnalisées par leur
  schéma OpenAPI, généré depuis les types Go et leurs marqueurs, et remplit
  les valeurs par défaut (V.8.1).
- **La réconciliation compare** l'état voulu à l'état réel, et rapproche :
  idempotente, réveillée par chaque changement, elle défait une dérive en
  une fraction de seconde (V.8.2).
- **Le statut** répond, en `conditions` standard, sur lesquelles
  `kubectl wait` attend (V.8.2).
- **Les `ownerReferences`** confient la suppression au ramasse-miettes ;
  **le finaliseur** retient la suppression le temps d'un ménage, et engage
  l'opérateur à tourner tant qu'il reste des ressources (V.8.3).
- **Des droits au plus juste**, déclarés à côté du code ; **un seul chef**
  parmi les copies, par un bail (V.8.3).
- **Le code**, pas à pas : [Go Demystified, chapitre
  V.16](https://laurentpoirierfr.github.io/golang-demystified/docs/approfondissements/kubernetes/).
