---
title: "I.2.1 L'image : un Dockerfile, des couches"
weight: 1
---

# I.2.1 L'image : un Dockerfile, des couches

## Le Dockerfile de la boutique

Une image se construit à partir d'un **Dockerfile** : une liste
d'instructions, exécutées dans l'ordre, versionnée avec le code. Voici celui
de la boutique ([`exemples/boutique/Dockerfile`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/exemples/boutique/Dockerfile)),
sans ses commentaires :

```dockerfile
FROM docker.io/library/golang:1.27 AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY *.go schema.sql ./
ARG VERSION=dev
RUN CGO_ENABLED=0 go build -trimpath \
    -ldflags "-s -w -X main.version=${VERSION}" -o /boutique .

FROM gcr.io/distroless/static-debian12:nonroot
LABEL org.opencontainers.image.source="https://github.com/…/k8s-demystified"
COPY --from=build /boutique /boutique
EXPOSE 8080
USER nonroot:nonroot
ENTRYPOINT ["/boutique"]
```

| Instruction | Ce qu'elle fait |
|---|---|
| `FROM` | part d'une image existante, ici l'image officielle de Go |
| `WORKDIR` | choisit le dossier de travail |
| `COPY` | copie des fichiers du poste dans l'image |
| `RUN` | exécute une commande pendant la construction |
| `ARG` | paramètre de construction (`--build-arg VERSION=0.1.0`) |
| `EXPOSE`, `USER`, `ENTRYPOINT` | décrivent comment lancer le conteneur : port, utilisateur, commande |

On construit avec `podman build -t boutique:dev exemples/boutique`. Le
dernier argument est le **contexte** : le dossier dont `COPY` peut lire les
fichiers.

## Des couches empilées

Chaque instruction qui modifie des fichiers produit une **couche** : la
différence entre le système de fichiers avant et après. L'image est la pile de
ces couches, en lecture seule ; un conteneur lancé depuis l'image y ajoute une
dernière couche, la sienne, en écriture.

![Les deux étapes du Dockerfile de la boutique : l'étape de construction, jetée, produit le binaire ; l'image livrée empile les couches de distroless et le binaire ; après une ligne de Go modifiée, seules les étapes à partir de COPY *.go sont refaites](couches.svg)

Ce découpage a deux conséquences, que montre la démonstration.

**Le cache.** Si une instruction et tout ce qui la précède n'ont pas changé,
le moteur réutilise la couche déjà construite. Le Dockerfile copie donc
d'abord `go.mod` et `go.sum`, télécharge les dépendances, et **ensuite
seulement** le code. Les dépendances changent rarement ; le code, à chaque
commit. Une ligne de Go modifiée ne relance ni le téléchargement des modules
ni les étapes qui le précèdent.

**Les étapes multiples** (*multi-stage build*). La première étape, `AS build`,
a besoin de toute la chaîne Go pour compiler. L'image livrée n'a besoin que du
résultat : la seconde étape part d'une image minimale (distroless : pas de
shell, pas de gestionnaire de paquets), et ne copie que le binaire avec
`COPY --from=build`. L'étape de construction est jetée.

## La démonstration

Le script [`demo.sh`](demo.sh) construit l'image trois fois, puis la compare
à une variante à une seule étape ([`Dockerfile.simple`](Dockerfile.simple)).
Sortie complète : [`resultats.txt`](resultats.txt). Conditions : Podman 5.7,
16 processeurs, images de base déjà téléchargées.

```text
== 1. Construction complète (--no-cache)
durée : 20,2 s, étapes reprises du cache : 0

== 2. Reconstruction, rien n'a changé
durée : 3,3 s, étapes reprises du cache : 11

== 3. Une ligne de main.go modifiée
durée : 16,7 s, étapes reprises du cache : 4
```

Sans changement, toutes les étapes viennent du cache. Après une ligne de Go
modifiée, les quatre premières sont reprises (`FROM`, `WORKDIR`, `COPY go.mod
go.sum`, `go mod download`) et la compilation repart. Elle reste l'étape la
plus longue : le cache de compilation de Go n'est pas conservé d'une
construction à l'autre.

Les couches de l'image livrée, de la plus récente à la plus ancienne :

```text
0B      #(nop) ENTRYPOINT ["/boutique"]
0B      #(nop) USER nonroot:nonroot
0B      #(nop) EXPOSE 8080
13.6MB  #(nop) COPY file:8717bc2f39ee4c...
0B      #(nop) LABEL org.opencontainers...
276kB   bazel build //common:cacerts_debian12_amd6...
…
2.42MB  bazel build @bookworm//tzdata/amd64:data_s...
328kB   bazel build @bookworm//base-files/amd64:da...
```

Le binaire de la boutique pèse 13,6 Mo. Le reste vient de l'image
distroless : certificats, fuseaux horaires, fichiers d'utilisateurs (ses
couches sont construites avec Bazel, d'où leur nom). Les instructions qui ne
touchent pas aux fichiers, comme `USER` ou `EXPOSE`, ne pèsent rien : ce sont
des métadonnées.

```text
image              taille  contenu
une étape         1185 Mo  Go : go1.27.4 shell : oui source : oui
deux étapes         16 Mo  Go : absent   shell : non source : non
```

L'image à une étape est 74 fois plus lourde. Chaque nœud du cluster devra la
télécharger, et elle embarque un compilateur, un shell et le code source :
autant d'outils pour un attaquant qui y entrerait, et autant de paquets à
surveiller pour les failles de sécurité.

> [!TIP]
> Ordonner le Dockerfile du plus stable au plus changeant : image de base,
> dépendances, puis code. Et livrer dans une image minimale, par une seconde
> étape. Pour Go, une image `distroless/static` suffit ; pour Java ou Python,
> une image d'exécution sans compilateur.

> [!WARNING]
> Un fichier copié dans une couche y reste, même si une instruction suivante
> le supprime : la couche précédente le contient toujours. Un mot de passe ou
> une clé copiés dans l'image sont lisibles par quiconque la télécharge. Les
> secrets ne passent jamais par l'image (chapitre III.1).

## Exercice

1. Lancer [`demo.sh`](demo.sh). Les durées changeront avec la machine ; l'ordre
   des résultats, non.
2. Dans une copie de `exemples/boutique/`, déplacer `COPY *.go schema.sql ./`
   **avant** `RUN go mod download`, modifier une ligne de `main.go` et
   reconstruire deux fois. Combien d'étapes sont reprises du cache, et que
   devient le téléchargement des modules ?
3. Comparer `podman history` des deux images de la démonstration :
   où sont passés les 1 185 Mo de l'image à une étape ?

La [page suivante](../conteneur/) lance l'image et la pilote.
