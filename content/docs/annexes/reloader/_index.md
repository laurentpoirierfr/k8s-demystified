---
title: "G. Redémarrer quand la configuration change : Reloader"
bookCollapseSection: true
weight: 7
---

# Annexe G — Redémarrer quand la configuration change : Reloader

Le chapitre [III.1](../../application/configuration/) l'a mesuré : quand
un ConfigMap change, un fichier monté suit en une minute environ, mais une
variable d'environnement ne change **jamais** dans un pod qui tourne. Le
chapitre [V.5](../../industrialisation/external-secrets/) l'a revu avec
un Secret recopié de Vault : ESO met le Secret à jour en quelques
secondes, la boutique garde l'ancien mot de passe jusqu'à son prochain
redémarrage. Kubernetes ne relie pas un ConfigMap ou un Secret aux pods
qui l'utilisent : modifier l'un ne touche pas les autres.

[**Reloader**](https://github.com/stakater/Reloader), de Stakater, fait ce
lien. C'est un contrôleur : il surveille les ConfigMaps et les Secrets,
et quand l'un d'eux change, il modifie les Deployments (ou StatefulSets,
DaemonSets…) qui le suivent ; Kubernetes les remplace alors pod par pod,
comme pour une nouvelle image. Une annotation suffit à s'abonner.

Cette annexe l'installe dans le **labo complet**
([annexe C.2](../labo-local/k8s-provisioner/)), par sa charte Helm, à la
version figée dans [`versions.env`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/versions.env)
(charte 2.2.21, Reloader v1.4.25).

| Situation | Ce qu'il faut savoir |
|---|---|
| Un ConfigMap change, la variable non | Reloader et `reloader.stakater.com/auto` |
| Ne redémarrer que pour ce qui compte | `auto` suit ce que le pod utilise ; `…/reload` nomme |
| Les clients pendant le redémarrage | le remplacement progressif, la sonde readiness |
| Une valeur fausse | Reloader redémarre quand même ; la sonde readiness protège |
| Un mot de passe tourné dans Vault | ESO, Reloader, et la base qui doit suivre |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| DELAI_ARRET changé, sans Reloader | 60 s plus tard : ancienne valeur, même révision |
| La même chose, avec l'annotation | nouvelle révision en 2 s, tout à jour en 5 s |
| Un ConfigMap que le pod n'utilise pas (`auto`) | aucun redémarrage |
| Requêtes pendant un redémarrage | 324 sur 324 en 200 |
| PGHOST faux | nouvelle copie jamais prête ; 339 requêtes sur 339 en 200 pendant ce temps |
| Mot de passe tourné dans Vault | Secret et nouvelle révision en 2 s ; nouvelle copie refusée par PostgreSQL ; 16 s après `ALTER USER`, fini ; 1 247 requêtes, toutes en 200 |

## Plan de l'annexe

1. [Installer, s'abonner](installer/) : la charte Helm, une annotation,
   ce que Reloader change dans le Deployment.
2. [Choisir ce qui redémarre](cibler/) : `auto` et `reload`, les clients
   pendant le redémarrage, une configuration fausse.
3. [Un secret tourné](rotation/) : Vault, ESO, Reloader, et PostgreSQL ;
   comparer avec les autres façons de faire.
