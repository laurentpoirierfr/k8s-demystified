---
title: "V.2.2 Voir avant de changer"
weight: 2
---

# V.2.2 Voir avant de changer

## Le diff, avant l'apply

Changer une valeur dans un fichier, c'est changer la production au
prochain `apply`. Avant, on veut **voir** ce qui va changer, objet par
objet. `helmfile diff` rend chaque release, et la compare à ce que Helm a
enregistré lors du dernier déploiement, grâce au greffon `helm-diff`. Avec
`--detailed-exitcode`, son code de sortie le dit à un script : 0, rien à
faire ; 2, des changements.

## La démonstration

Le script [`demo.sh`](demo.sh) installe la recette dans le **labo
complet**, puis modifie le fichier (dans une copie) et le cluster (à la
main), et regarde ce que voit `helmfile`. Sortie complète :
[`resultats.txt`](resultats.txt).

**Le bandeau change dans le fichier** :

```text
== 1. Le bandeau change dans le fichier
$ helmfile -e recette diff --detailed-exitcode
  boutique-recette, vitrine-podinfo, Deployment (apps) has changed:
  -             value: "Recette : rien n'est à vendre ici"
  +             value: "Recette : la caisse est ouverte"
  code de sortie : 2
```

Le diff montre exactement la ligne qui change, dans l'objet qui la porte :
la variable du bandeau, dans le Deployment de la vitrine. Code de sortie 2 :
une chaîne d'intégration peut afficher ce diff en revue, et ne déployer
qu'après accord.

**`helmfile apply`** :

```text
== 2. helmfile apply
$ helmfile -e recette apply
  Comparing release=boutique
  Comparing release=vitrine
  Upgrading release=vitrine
$ helmfile -e recette diff --detailed-exitcode
  (aucune différence)
  code de sortie : 0
```

Seule la vitrine est mise à jour ; la boutique, inchangée, n'est pas
touchée. Après l'`apply`, le diff est vide.

**La vitrine passe à 3 copies, à la main** :

```text
== 3. La vitrine passe à 3 copies, à la main
  copies de la vitrine : 3
$ helmfile -e recette diff --detailed-exitcode
  (aucune différence)
  code de sortie : 0
$ helmfile -e recette diff --detailed-exitcode --diff-args --three-way-merge
  boutique-recette, vitrine-podinfo, Deployment (apps) has changed:
  -   replicas: 3
  +   replicas: 1
  code de sortie : 2
$ helmfile -e recette apply --diff-args --three-way-merge
  Upgrading release=vitrine
  copies de la vitrine : 3
  révision de la vitrine : 3
```

Quelqu'un a passé la vitrine à 3 copies par `kubectl scale`. Le `diff`
ordinaire ne voit **rien** : il compare le rendu du chart à la release
**enregistrée**, qui dit toujours une copie, et ignore le cluster. Avec
`--three-way-merge`, helm-diff tient compte de l'état réel, et voit la
dérive. Mais l'`apply` ne la **corrige pas** : Helm calcule sa
modification entre l'ancien et le nouveau rendu, et `replicas` n'a pas
changé de l'un à l'autre. Une révision de plus, et toujours 3 copies.

![Le rendu et la release disent une copie, le cluster trois ; le diff ordinaire ne voit rien, le diff three-way voit la dérive, l'apply ne la corrige pas](derive.svg)

> [!WARNING]
> Helmfile, comme Helm, n'est pas un gardien : il applique un changement
> **quand on le lui demande**, et ne surveille pas le cluster entre deux
> `apply`. Une modification à la main survit, invisible au `diff` ordinaire.
> Un outil qui compare sans cesse le cluster au dépôt, et le remet en état,
> c'est Argo CD, au chapitre V.3.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter `--suppress-secrets` au diff, puis changer le mot de passe de
   PostgreSQL dans les valeurs. Que montre le diff, avec et sans l'option ?
3. Pour corriger la dérive des 3 copies par Helmfile, que faut-il changer
   dans le fichier ? Et pour la remettre à 1 ensuite ?
