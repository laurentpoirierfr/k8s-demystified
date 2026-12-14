---
title: "V.3.1 De git à l'image"
weight: 1
---

# V.3.1 De git à l'image

## Deux moitiés, et une frontière

Livrer une nouvelle version de la boutique, c'est deux métiers :

- l'**intégration continue** (*CI*) part du code : elle le teste, construit
  l'image, et la range dans un registre, versionnée ;
- le **déploiement continu** (*CD*) part d'une version déjà construite : il
  l'amène dans un environnement, et l'y maintient.

Entre les deux, une frontière nette : la chaîne d'intégration ne touche
**jamais** au cluster. Elle publie une image, puis écrit la nouvelle version
dans un **dépôt de déploiement**, par un commit. C'est le cluster qui tire
son état de ce dépôt : c'est le **GitOps** (page V.3.2).

![L'intégration continue, du tag au registre ; le déploiement continu, du dépôt de déploiement au cluster, tiré par Argo CD ; entre les deux, un commit](chaine.svg)

## La chaîne de la boutique

La boutique a sa chaîne d'intégration depuis le premier chapitre, sur
GitHub Actions ([`.github/workflows/boutique.yml`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/.github/workflows/boutique.yml)).
Elle se déclenche à chaque modification du code, et publie l'image pour un
tag `boutique-vX.Y.Z` :

```yaml
on:
  push:
    branches: [main, develop]
    paths: ["exemples/boutique/**", ".github/workflows/boutique.yml"]
    tags: ["boutique-v*"]
jobs:
  test:                           # gofmt, go vet, go test -race
  image:
    needs: test                   # pas d'image si un test échoue
    steps:
      - uses: docker/build-push-action@v6
        with:
          platforms: linux/amd64,linux/arm64
          push: ${{ steps.meta.outputs.publier == 'true' }}
```

Sur une branche, l'image est construite (pour vérifier qu'elle se
construit), mais pas publiée ; sur un tag, elle est publiée sous le numéro
du tag, et sous `latest`.

## La démonstration

Le script [`demo.sh`](demo.sh) ne relance rien : il interroge GitHub (`gh`)
et le registre, sur les vraies exécutions des chapitres précédents. Sortie
complète : [`resultats.txt`](resultats.txt).

**Les dernières exécutions du workflow** :

```text
== 1. Les dernières exécutions du workflow boutique
  RÉFÉRENCE         QUOI     RÉSULTAT  LE          DURÉE
  main              branche  success   2026-12-08  7 min 46 s
  boutique-v0.4.0   tag      success   2026-12-08  5 min 39 s
  develop           branche  success   2026-12-08  4 min 50 s
  main              branche  success   2026-12-07  5 min 50 s
  boutique-v0.3.0   tag      success   2026-12-07  5 min 20 s
  develop           branche  success   2026-12-07  7 min 19 s
  boutique-v0.2.0   tag      success   2026-12-05  5 min 27 s
  main              branche  success   2026-11-30  6 min 48 s
```

Chaque version de la boutique (0.2.0, 0.3.0, 0.4.0) a été publiée par un
tag, en cinq minutes et demie environ ; les branches `main` et `develop`
passent par les mêmes tests.

**La publication de la 0.4.0, étape par étape** :

```text
== 2. La publication de la 0.4.0, étape par étape
  tâche test   success, 34 s
    Run actions/checkout@v4                             1 s
    Run actions/setup-go@v5                             3 s
    Format                                              0 s
    Run go vet ./...                                    3 s
    Run go test -race -count=1 ./...                   23 s
  tâche image  success, 300 s
    Run actions/checkout@v4                             1 s
    Version et nom de l'image                           0 s
    Run docker/setup-buildx-action@v3                   7 s
    Run docker/login-action@v3                          1 s
    Run docker/build-push-action@v6                   272 s
```

Les tests prennent 34 s, dont 23 pour `go test -race`. L'essentiel du temps
part dans la construction des deux images : l'image arm64 est construite
sur une machine amd64, par émulation, ce qui coûte plusieurs minutes.

**L'image publiée** :

```text
== 3. L'image publiée
  boutique:0.4.0, une liste de manifestes (v1+json) :
    linux/amd64  sha256:c03dd12fdc66…
    linux/arm64  sha256:58ef37518419…
  latest : la même liste, au même moment (le dernier tag publié)
```

`boutique:0.4.0` n'est pas une image, mais une **liste** de deux images, une
par architecture : un nœud arm64 (un Mac récent, une instance Graviton)
tire la sienne, sans rien demander. Et `latest` désigne la même liste :
pratique pour essayer, à proscrire dans un manifeste, puisqu'il change à
chaque version (chapitre I.2).

> [!TIP]
> Dans un manifeste, une image se désigne par son **tag de version**
> (`0.4.0`), voire par son **empreinte** (`@sha256:…`), qui ne peut pas
> changer. Jamais par `latest` : le même manifeste installerait deux
> versions différentes à deux dates différentes.

## Le dernier maillon

La chaîne de la boutique s'arrête au registre. Le dernier maillon, écrire
`newTag: 0.4.0` dans le dépôt de déploiement, est fait à la main dans ce
livre (pages suivantes), et automatisé en vrai : une étape de plus dans le
workflow, qui ouvre une demande de fusion sur le dépôt de déploiement, ou
un outil qui surveille le registre (Argo CD Image Updater, Renovate). La
demande de fusion a un mérite : quelqu'un relit le changement de
production avant qu'il ne parte.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Quelle étape du workflow faudrait-il ajouter pour écrire le nouveau tag
   dans le dépôt de déploiement ? De quels droits a-t-elle besoin ?
3. Retirer `linux/arm64` des plateformes : combien de temps gagnerait la
   publication, et qui en paierait le prix ?
