---
title: "I.2.3 Le registre : nommer, publier, récupérer"
weight: 3
---

# I.2.3 Le registre : nommer, publier, récupérer

## Le registre

L'image de la boutique est sur le poste du développeur. Pour qu'un serveur, ou
les nœuds d'un cluster, puissent la lancer, il faut la déposer dans un
**registre** : un serveur qui range les images et les distribue. On y
**pousse** une image (`push`) ; on en **tire** une (`pull`).

Les registres publics les plus connus sont Docker Hub (`docker.io`) et le
registre de GitHub (`ghcr.io`). Chaque cloud a le sien, et une entreprise a
souvent un registre interne (Harbor, Nexus, Artifactory), qui garde ses images
privées et une copie des images publiques qu'elle utilise. Dans l'image du
port, le registre est l'entrepôt d'où partent les conteneurs : Kubernetes
n'embarque jamais une image qu'il ne peut pas y trouver.

## Anatomie d'un nom d'image

![Un nom d'image se lit registre, compte, dépôt, tag et empreinte ; la CI pousse l'image dans le registre, chaque nœud tire celle de son architecture](nom.svg)

Un nom d'image dit **où** elle est (le registre), **à qui** (le compte),
**quoi** (le dépôt), **quelle version** (le tag) et, en option, **quel
contenu exact** (l'empreinte). Sans registre, Docker complète le nom :
`postgres:18` devient `docker.io/library/postgres:18`. Podman, lui, refuse de
deviner sans configuration, ce qui évite de tirer une image homonyme d'un autre
registre. Ce livre écrit toujours les noms complets.

## La démonstration

Le script [`demo.sh`](demo.sh) tire l'image publiée par la CI, puis joue avec
un registre local lancé dans un conteneur. Sortie complète :
[`resultats.txt`](resultats.txt).

**L'image publiée sur GHCR**, tirée sans compte (le script abrège les
empreintes à leurs 12 premiers caractères, comme le font les outils) :

```text
image       : ghcr.io/laurentpoirierfr/boutique:0.1.0
plateformes : linux/amd64, linux/arm64
empreinte de l'index (toutes plateformes) : sha256:b06f7e72b183…
empreinte de l'image amd64 téléchargée    : sha256:d62d65e7945f…
version     : 0.1.0
```

Le tag `0.1.0` désigne un **index** : une liste qui donne, pour chaque
architecture, l'image à tirer. Le poste, en `amd64`, a reçu celle de sa
plateforme ; un nœud `arm64` aurait reçu l'autre, sous le même nom. Il y a
donc deux empreintes : celle de l'index, qui couvre toutes les plateformes, et
celle de l'image téléchargée. Lancée, l'image répond bien `"version":"0.1.0"`,
la version passée à la construction par la CI.

**Un registre local** : pousser, puis lister.

```text
catalogue   : {"repositories":["boutique"]}
tags        : {"name":"boutique","tags":["0.1.0"]}
empreinte   : sha256:755ca37880b7…
```

**Un tag peut bouger.** On construit une version 2.0.0 de la boutique, et on
la pousse sous le même tag `0.1.0` :

```text
empreinte du tag 0.1.0, avant : sha256:755ca37880b7…
empreinte du tag 0.1.0, après : sha256:195a8b1a3094…
pull par tag      localhost:5005/boutique:0.1.0 → version 2.0.0
pull par empreinte localhost:5005/boutique@sha256:755ca37880b7… → version 1.0.0
```

Le registre a accepté sans broncher : un tag n'est qu'une étiquette, que le
dernier `push` déplace. Qui tire `boutique:0.1.0` reçoit maintenant la
version 2.0.0. L'empreinte, elle, est calculée sur le contenu : elle désigne
toujours la même image, et la version 1.0.0 reste joignable par elle.

## Tag ou empreinte

| | Tag (`:0.1.0`, `:latest`) | Empreinte (`@sha256:…`) |
|---|---|---|
| Lisible par un humain | ✅ | ❌ |
| Désigne toujours le même contenu | ❌ un `push` peut le déplacer | ✅ par construction |
| Usage | nommer les versions, à la construction et dans les discussions | dire exactement ce qui tourne en production |

> [!WARNING]
> `latest` n'est pas « la dernière version » : c'est un tag comme un autre, que
> chaque `push` sans tag explicite déplace. Une image en `latest` ne dit pas ce
> qui tourne, et deux nœuds peuvent en lancer deux versions différentes. Ce
> livre ne déploie jamais `latest`.

> [!TIP]
> Un tag par version, jamais repoussé (`0.1.0`, `0.1.1`…), suffit le plus
> souvent : beaucoup de registres savent rendre les tags immuables. Pour une
> garantie absolue, on déploie par empreinte, ce que les outils du chapitre V
> savent faire automatiquement.

## L'image de la boutique, publiée par GitHub Actions

Personne ne pousse l'image de la boutique depuis son poste. Le workflow
[`boutique.yml`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/.github/workflows/boutique.yml)
le fait à chaque tag `boutique-vX.Y.Z` :

1. il lance les tests de l'API ;
2. il construit l'image pour `linux/amd64` et `linux/arm64`, avec la version
   du tag passée en `--build-arg VERSION=…` ;
3. il la pousse sur `ghcr.io/laurentpoirierfr/boutique:X.Y.Z`.

L'image publiée est ainsi toujours celle d'un commit identifié, construite de
la même façon, et le registre la sert à qui en a besoin : le labo dès le
chapitre II.3, Argo CD au chapitre V.3.

## Exercice

1. Lancer [`demo.sh`](demo.sh). Les empreintes du registre local changeront
   (une image reconstruite n'a pas la même date) ; celles de GHCR, non.
2. Tirer et lancer l'image publiée :
   `podman run --rm -p 8080:8080 ghcr.io/laurentpoirierfr/boutique:0.1.0`,
   puis `curl localhost:8080/`. Que répond `/readyz`, sans base ?
3. Afficher l'index : `podman manifest inspect ghcr.io/laurentpoirierfr/boutique:0.1.0`.
   Combien d'entrées contient-il, et pour quelles plateformes ?

## Ce qu'il faut retenir du chapitre

- **Une image se construit depuis un Dockerfile, couche par couche.** Ordonner
  du plus stable au plus changeant pour profiter du cache : une ligne de Go
  modifiée ne doit pas retélécharger les dépendances.
- **On ne livre que ce qui sert à l'exécution.** Une seconde étape minimale
  fait passer l'image de la boutique de 1 185 Mo à 16 Mo, sans compilateur,
  sans shell et sans code source.
- **Un conteneur est une instance d'une image, avec des états.** `stop` envoie
  `SIGTERM` puis `SIGKILL` après un délai de grâce ; une application doit
  s'arrêter proprement sur `SIGTERM`.
- **Une application en conteneur journalise sur sa sortie standard et se
  configure par l'environnement.** Le moteur, puis Kubernetes, s'occupent du
  reste.
- **Un tag peut bouger, une empreinte jamais.** On publie par version depuis
  la CI, on ne déploie jamais `latest`, et l'empreinte dit exactement ce qui
  tourne.
