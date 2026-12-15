---
title: "G.1 Installer, s'abonner"
weight: 1
---

# G.1 Installer, s'abonner

## Un contrôleur de plus

Reloader est un Deployment d'un pod, dans son espace de noms `reloader`.
Il lit, par l'API de Kubernetes, tous les ConfigMaps et Secrets du
cluster, et les Deployments, StatefulSets, DaemonSets qui portent ses
annotations. Il ne touche à rien d'autre : pas de webhook, pas de
ressource personnalisée. Ses droits sont ceux qu'il lui faut, en
lecture sur les ConfigMaps et les Secrets, en écriture sur les objets
qu'il redémarre : lire tous les Secrets du cluster est un droit fort, à
réserver à un outil de confiance (chapitre
[IV.4](../../../exploitation/securite/)).
Sa charte Helm permet de le limiter à certains espaces de noms
(`watchGlobally: false`, `namespaceSelector`).

[`reloader.sh`](../reloader.sh) l'installe, avec les réglages de
[`reloader-valeurs.yaml`](../reloader-valeurs.yaml), écrits même quand ils
sont ceux par défaut, pour qu'on les voie. [`demo.sh`](demo.sh)
([résultats](resultats.txt)) commence par là :

```text
== 1. Installer Reloader
$ ../reloader.sh
Reloader v1.4.25
$ kubectl -n reloader get deploy
NAME                READY   UP-TO-DATE   AVAILABLE   AGE
reloader-reloader   1/1     1            1           8m20s
```

## Sans Reloader

La boutique du chapitre III.1 lit ses réglages dans le ConfigMap
`boutique-config`, en variables d'environnement (`envFrom`). La vitrine,
qui a un shell, lit le même ConfigMap et sert de témoin :

```text
== 2. Sans Reloader
  DELAI_ARRET vu par la vitrine : 5s ; révision de la boutique : 1
$ kubectl -n boutique patch configmap boutique-config --type=merge -p \
    '{"data":{"DELAI_ARRET":"10s"}}'
configmap/boutique-config patched
  60 s plus tard : DELAI_ARRET vu par la vitrine : 5s ; révision : 1
  boutique-75c9f87fc8-crmjh 1/1 Running 67s
  boutique-75c9f87fc8-w2l9p 1/1 Running 67s
```

Rien ne bouge : ni la variable, ni le Deployment, ni ses pods. C'est
voulu : redémarrer des pods est une décision, que Kubernetes ne prend pas
à votre place.

## Une annotation

![Comment Reloader fait redémarrer les pods](cycle.svg)

```text
== 3. Avec l'annotation de Reloader
$ kubectl -n boutique annotate deploy boutique vitrine \
    reloader.stakater.com/auto=true
deployment.apps/boutique annotated
deployment.apps/vitrine annotated
  DELAI_ARRET passe à 20s dans le ConfigMap
  nouvelle révision de la boutique au bout de 2 s
  les deux Deployments à jour au bout de 5 s
  DELAI_ARRET vu par la vitrine : 20s ; révision de la boutique : 2
  boutique-59bbbd48d7-8cnjd 1/1 Running 9s
  boutique-59bbbd48d7-kr8fx 1/1 Running 11s
ce que Reloader a ajouté au Deployment :
$ kubectl -n boutique get deploy boutique -o yaml | grep -A1 STAKATER
        - name: STAKATER_BOUTIQUE_CONFIG_CONFIGMAP
          value: f73fc7c27a2db1b566337d37005825c77f4995cc
le journal de Reloader :
  Changes detected in 'boutique-config' of type 'CONFIGMAP' in namespace
    'boutique'; updated 'boutique' of type 'Deployment' in namespace
    'boutique'
  Changes detected in 'boutique-config' of type 'CONFIGMAP' in namespace
    'boutique'; updated 'vitrine' of type 'Deployment' in namespace 'boutique'
```

L'annotation `reloader.stakater.com/auto: "true"` abonne un Deployment à
**tous** les ConfigMaps et Secrets qu'il utilise. Reloader ne redémarre
rien lui-même : il ajoute au modèle de pod une variable dont la valeur
est une empreinte du ConfigMap. Le modèle a changé, donc le Deployment
fait ce qu'il fait pour une nouvelle image : un nouveau ReplicaSet, et un
remplacement progressif (chapitre [II.4](../../../fondations/deployments/)).
La révision change, `kubectl rollout undo` sait y revenir, et l'historique
dit qui a redémarré quoi.

Une autre stratégie (`reloadStrategy: annotations`) met l'empreinte dans
une annotation du modèle plutôt que dans une variable : le résultat est le
même ; elle évite une variable inattendue dans le conteneur, et convient
mieux à un outil GitOps, qui verrait la variable comme une dérive par
rapport au dépôt (chapitre [V.3](../../../industrialisation/gitops/)).
