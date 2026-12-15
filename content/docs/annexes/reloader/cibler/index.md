---
title: "G.2 Choisir ce qui redémarre"
weight: 2
---

# G.2 Choisir ce qui redémarre

## Trois façons de s'abonner

Redémarrer une application coûte : des connexions coupées, des caches
vidés, quelques secondes à moitié de capacité. Reloader ne redémarre
donc que ce qu'on lui désigne, par des annotations :

| Annotation, sur le Deployment | Ce qui le fait redémarrer |
|---|---|
| `reloader.stakater.com/auto: "true"` | tout ConfigMap ou Secret que ses pods utilisent (variables, `envFrom`, volumes) |
| `configmap.reloader.stakater.com/reload: "a,b"` | les ConfigMaps nommés, utilisés ou non |
| `secret.reloader.stakater.com/reload: "c"` | les Secrets nommés, utilisés ou non |
| `reloader.stakater.com/search: "true"` | les ConfigMaps et Secrets utilisés qui portent eux-mêmes `reloader.stakater.com/match: "true"` |

`auto` est le plus simple ; `reload` le plus explicite, et le seul qui
suive un objet que le pod ne monte pas (une configuration lue par l'API,
par exemple) ; `search` et `match` laissent le propriétaire du ConfigMap
décider s'il déclenche des redémarrages. Une annotation
`reloader.stakater.com/ignore: "true"` sur un ConfigMap ou un Secret
l'exclut dans tous les cas.

[`demo.sh`](demo.sh) ([résultats](resultats.txt)) ajoute à la boutique du
III.1 un ConfigMap `promotions`, qu'aucun pod n'utilise :

```text
== 1. auto : ce que le pod utilise
  boutique : reloader.stakater.com/auto=true ; révision 1
$ kubectl -n boutique patch configmap promotions --type=merge -p \
    '{"data":{"code":"NOEL20"}}'
configmap/promotions patched
  20 s plus tard : révision de la boutique 1
```

`promotions` n'est pas dans le modèle de pod de la boutique : `auto` ne
le suit pas.

```text
== 2. reload : un ConfigMap nommé
$ kubectl -n boutique annotate deploy vitrine \
    configmap.reloader.stakater.com/reload=promotions
deployment.apps/vitrine annotated
$ kubectl -n boutique patch configmap promotions --type=merge -p \
    '{"data":{"code":"NOEL30"}}'
configmap/promotions patched
  vitrine : révision 2 ; boutique : révision 1
  Changes detected in 'promotions' of type 'CONFIGMAP' in namespace
    'boutique'; updated 'vitrine' of type 'Deployment' in namespace 'boutique'
```

## Les clients pendant le redémarrage

Un redémarrage par Reloader est un remplacement progressif ordinaire :
un nouveau pod, prêt, puis un ancien arrêté. Ce que voient les clients
dépend de la boutique, pas de Reloader : la sonde readiness (chapitre
[III.4](../../../application/sondes/)) et l'arrêt propre, qui sert encore
pendant `DELAI_ARRET` (chapitre [II.4](../../../fondations/deployments/)).

```text
== 3. Pendant un redémarrage
  40 s de requêtes ; DELAI_ARRET change au bout de 5 s
  324 × 200
  boutique : révision 2
```

Aucune requête perdue. Sans sonde readiness ni arrêt propre, la même
modification aurait coûté des erreurs à chaque changement de
configuration : Reloader rend les redémarrages fréquents, il faut qu'ils
soient sans effet pour les clients.

## Une configuration fausse

Reloader ne vérifie pas la configuration : il redémarre. Une faute de
frappe dans le ConfigMap part donc en production à la vitesse de
Reloader, sans relecture.

```text
== 4. Une configuration fausse
  PGHOST passe à « introuvable » dans le ConfigMap
  Reloader : révision 3 ; 40 s de requêtes
  339 × 200
  boutique-54f64b9478-lsz7f 1/1 Running 73s
  boutique-54f64b9478-xfgb2 1/1 Running 75s
  boutique-6dd6fdf859-b7txp 0/1 Running 40s
$ kubectl -n boutique get deploy boutique
NAME       READY   UP-TO-DATE   AVAILABLE   AGE
boutique   2/2     1            2           2m1s
  PGHOST revient à « postgres »
  révision 4 :
  boutique-54f64b9478-lsz7f 1/1 Running 80s
  boutique-54f64b9478-xfgb2 1/1 Running 82s
```

Le nouveau pod ne trouve pas sa base : il n'est jamais prêt. Le
Deployment attend, et garde les deux anciens pods (avec deux copies, un
remplacement progressif n'en arrête aucune tant que la nouvelle n'est pas
prête) : les clients ne voient rien, le déploiement est bloqué. C'est la
sonde readiness, encore, qui protège.

En remettant la bonne valeur, l'empreinte du ConfigMap redevient celle
de la révision 2 : le Deployment retrouve l'ancien ReplicaSet, le
renumérote (révision 4), et supprime le pod fautif. Les pods qui
tournaient n'ont jamais été arrêtés.

> [!WARNING]
> Un ConfigMap suivi par Reloader devient un déploiement : il mérite la
> même relecture que le code, dans git (chapitre
> [V.3](../../../industrialisation/gitops/)). Un nom à empreinte
> (Kustomize, page suivante) a le même effet, mais passe par le
> pipeline.
