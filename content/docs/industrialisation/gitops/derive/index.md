---
title: "V.3.3 Dérive, retour arrière, nettoyage"
weight: 3
---

# V.3.3 Dérive, retour arrière, nettoyage

## Un gardien, pas seulement un livreur

Helmfile appliquait un changement quand on le lui demandait, et laissait en
place une modification faite à la main (page V.2.2). Argo CD **compare sans
cesse** l'état voulu, dans git, à l'état réel, dans le cluster. Ce qu'il
fait d'un écart dépend de son réglage :

- **`selfHeal`** : corriger d'office une modification faite à la main, ou
  seulement la signaler ;
- **`prune`** : supprimer du cluster ce qui a disparu de git, ou le laisser.

Et le **retour arrière** n'est plus une commande à part : c'est un commit,
qui annule le précédent.

![Argo CD compare git et le cluster, et rapproche l'un de l'autre : un commit est appliqué, une modification à la main est signalée ou corrigée, un fichier retiré est supprimé](boucle.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) déploie la recette par Argo CD dans le
**labo complet** (comme à la page précédente), puis la modifie à la main,
la casse par un commit, et lui ajoute puis retire une vitrine. Sortie
complète : [`resultats.txt`](resultats.txt).

```text
boutique-recette : Synced, Healthy, révision 679b1f6
```

**À la main, sans `selfHeal`** :

```text
== 1. La boutique passe à 3 copies, à la main (selfHeal: false)
  copies demandées : 3 ; boutique-recette : OutOfSync, Healthy, révision 679b1f6
  hors de git : Deployment boutique
```

La boutique passe à 3 copies par `kubectl scale`. Argo CD le voit : le
Deployment est **hors de git**, et l'Application passe `OutOfSync`. Mais il
ne corrige rien : l'écart reste visible, dans l'interface et dans les
alertes, jusqu'à ce que quelqu'un décide.

**Le même, avec `selfHeal`** :

```text
== 2. Le même, avec selfHeal
  selfHeal activé : copies ramenées à 1 en 2 s
  à la main, encore : corrigée en 2 s ; Synced, Healthy, révision 679b1f6
```

`selfHeal` activé, Argo CD remet la boutique à 1 copie en une à trois
secondes, et recommence à chaque modification à la main. Dans un
environnement en GitOps, la seule façon de changer le cluster est de
changer git. Un correctif urgent passe donc, lui aussi, par un commit (ou
par la suspension assumée de `selfHeal`, le temps de l'incident).

**Un commit casse la boutique** :

```text
== 3. Un commit casse la boutique ; git revert
  après « Recette : boutique 9.9.9 » : Synced, Progressing, révision 70ffd0f
  boutique-67c4b859f9-f5t7l ImagePullBackOff
  boutique-74fb64cdb6-m9hxt Running
$ git revert HEAD ; git push
  après « Revert "Recette : boutique 9.9.9" » :
    Synced, Healthy, révision cc38297 ; 3 s
  cc38297 Revert "Recette : boutique 9.9.9"
  70ffd0f Recette : boutique 9.9.9
  679b1f6 Recette de la boutique : la base et sa déclinaison
```

Le commit demande une image qui n'existe pas. Argo CD l'applique (il est
`Synced`, conforme à git), mais l'Application reste `Progressing` : le
nouveau pod ne démarre pas (`ImagePullBackOff`, chapitre IV.2). L'ancienne
copie, elle, sert toujours : le déploiement progressif (chapitre II.4)
n'arrête une copie qu'une fois la nouvelle prête. Le retour arrière est un
**`git revert`**, poussé comme n'importe quel commit : quelques secondes
plus tard, tout est sain. Et l'historique dit tout : la panne, et sa
correction.

**Une vitrine ajoutée, puis retirée** :

```text
== 4. Une vitrine ajoutée, puis retirée
  après « Recette : une vitrine » : boutique postgres vitrine
  après « Recette : plus de vitrine » : boutique postgres
```

Un commit ajoute la vitrine : elle est créée. Un commit retire son fichier :
avec `prune`, Argo CD la **supprime** du cluster. Sans `prune`, elle
resterait, orpheline, signalée mais en place.

> [!WARNING]
> `prune` supprime ce qui disparaît de git, réclamations de stockage
> comprises : un fichier retiré par erreur peut emporter des données. Une
> annotation (`argocd.argoproj.io/sync-options: Prune=false`) protège un
> objet précieux, comme la réclamation de PostgreSQL.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Avec `selfHeal`, changer à la main la ConfigMap de la boutique. Que se
   passe-t-il, et en combien de temps ?
3. Protéger la réclamation de PostgreSQL par `Prune=false`, puis retirer
   `postgres.yaml` de la base. Que devient la base de données ?

## Ce qu'il faut retenir du chapitre

- **L'intégration continue s'arrête au registre** : tester, construire,
  publier une image versionnée (et multi-architecture), sans jamais toucher
  au cluster (V.3.1).
- **Une image se désigne par sa version, jamais par `latest`**.
- **En GitOps, le cluster tire son état de git** : une Application Argo CD
  suit un dépôt, un chemin, une branche ; déployer, c'est commiter (V.3.2).
- **Prévenu par un webhook, Argo CD suit un commit en quelques secondes** ;
  sinon, à sa relecture suivante, toutes les 3 minutes ou plus.
- **`selfHeal` corrige la dérive en une à trois secondes** ; sans lui,
  l'écart est signalé (`OutOfSync`), pas corrigé (V.3.3).
- **Le retour arrière est un `git revert`** ; **`prune`** supprime ce qui a
  quitté git, avec la prudence que cela demande.

Le chapitre V.4 se demande où faire tourner tout cela : un cloud managé, ou
son propre cluster.
