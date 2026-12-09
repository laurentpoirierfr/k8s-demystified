---
title: "III.6.2 Les volumes du pod"
weight: 2
---

# III.6.2 Les volumes du pod

## Où vivent les données, et combien de temps

Un volume se déclare au niveau du **pod** (`volumes`), et se monte dans
chaque conteneur qui en a besoin (`volumeMounts`). Le chapitre III.1 a monté
des ConfigMaps et des Secrets, le chapitre III.2 des `emptyDir` et des
réclamations. Ce qui les distingue tient en deux questions : **où** sont les
données, et **combien de temps** elles durent.

![Les volumes rangés par lieu et durée de vie : couche d'écriture, emptyDir, objets de l'API, réclamation, hostPath](volumes.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) monte trois sortes de volumes dans des
conteneurs busybox du **labo complet**. Sortie complète :
[`resultats.txt`](resultats.txt).

### `emptyDir` en mémoire

Avec `medium: Memory`, un `emptyDir` n'est plus sur le disque du nœud mais en
**mémoire** (un `tmpfs`) : plus rapide, effacé avec le pod, et jamais écrit
sur un disque, ce qui convient à un cache ou à un fichier sensible de courte
durée ([`memoire.yaml`](memoire.yaml)) :

```yaml
      resources:
        limits:
          memory: 64Mi
      volumeMounts:
        - name: cache
          mountPath: /cache
  volumes:
    - name: cache
      emptyDir:
        medium: Memory          # en mémoire, pas sur le disque du nœud
```

```text
== 1. emptyDir en mémoire, limite de 64Mi
    /cache : tmpfs, 64.0M
  écrire 30 Mi dans /cache :
    31457280 bytes (30.0MB) copied, 0.033323 seconds, 900.3MB/s
  0 redémarrage, dernier arrêt : aucun
  écrire 50 Mi de plus (80 Mi au total) :
  1 redémarrage, dernier arrêt : OOMKilled
  après le redémarrage, /cache contient :
    31457280 a
    33386496 b
```

Le `tmpfs` prend la taille de la limite de mémoire du conteneur, 64 Mi. Les
30 premiers Mi passent. À 80 Mi, le conteneur est **tué**, `OOMKilled`,
comme à la page III.5.2 : la mémoire d'un `emptyDir` en mémoire est **comptée
dans la limite** du conteneur qui l'écrit. Et après le redémarrage, `/cache`
contient toujours ses fichiers, 30 Mi et les 32 Mi écrits avant le coup
fatal : le volume vit avec le **pod**, pas avec le conteneur. Le conteneur
relancé démarre donc avec 62 Mi déjà pris sur ses 64.

> [!WARNING]
> Un `emptyDir` en mémoire sans `sizeLimit` peut tuer son propre conteneur,
> en boucle si l'application le remplit au démarrage. Fixer `sizeLimit`, et
> compter cette mémoire dans la request et la limit du conteneur.

### Un volume projeté

`projected` réunit plusieurs sources dans **un seul dossier**
([`projete.yaml`](projete.yaml)) : un Secret, une ConfigMap, un jeton
d'identité du pod, et la **downward API**, qui donne au conteneur des
informations sur son propre pod :

```yaml
          - downwardAPI:            # la downward API, en fichiers
              items:
                - path: pod
                  fieldRef:
                    fieldPath: metadata.name
                - path: etiquettes
                  fieldRef:
                    fieldPath: metadata.labels
                - path: limite-memoire
                  resourceFieldRef:
                    containerName: shell
                    resource: limits.memory
                    divisor: 1Mi
          - serviceAccountToken:    # un jeton pour parler à l'API, ou à Vault
              path: jeton
              expirationSeconds: 3600
```

```text
== 2. Un volume projeté
  ls /etc/boutique :
    bandeau.txt etiquettes jeton limite-memoire password pod
  pod :
    projete
  etiquettes :
    app="projete"
    equipe="catalogue"
  limite-memoire :
    32
  bandeau.txt :
    Soldes d'hiver, -20 % sur les moulins
  jeton : 1128 octets
  variable NOEUD : controlplane
  derrière les fichiers, des liens :
    ..data -> ..2026_12_09_17_30_32.516464244
    pod -> ..data/pod
```

Le conteneur lit son nom, ses étiquettes, sa propre limite de mémoire (en
Mi), sans rien demander à l'API de Kubernetes. Une application peut ainsi
dimensionner ses caches d'après sa limite, ou signer ses journaux du nom de
son pod. La downward API existe aussi en **variables d'environnement**
(`NOEUD` ici), mais une variable est figée au démarrage, quand un fichier
suit les changements (les étiquettes, par exemple).

Le **jeton** est celui du compte de service du pod, avec une audience et une
durée choisies : le kubelet le renouvelle avant son expiration. C'est lui
qu'un pod présente à l'API de Kubernetes, ou à Vault (chapitre V.5).

Derrière les fichiers, des **liens** : chaque fichier pointe dans `..data`,
lui-même un lien vers un dossier daté. Pour une mise à jour, le kubelet écrit
un nouveau dossier, puis bascule `..data` d'un coup : l'application ne lit
jamais un mélange d'ancien et de nouveau. C'est aussi pourquoi un fichier
monté par `subPath`, qui court-circuite ces liens, n'est jamais mis à jour
(chapitre III.1.3).

### `hostPath` : les fichiers du nœud

`hostPath` monte un dossier **du nœud lui-même** ([`hote.yaml`](hote.yaml)),
ici `/etc`, en lecture seule, sur `controlplane` :

```text
== 3. hostPath : /etc du nœud
  le pod tourne sur : controlplane
  /noeud/etc/hostname : controlplane
  /noeud/etc/kubernetes :
    admin.conf audit controller-manager.conf kube-apiserver.yaml.pre-kms
    kubeadm-config.yaml kubelet.conf manifests pki scheduler.conf
    super-admin.conf
  admin.conf, les clés d'administrateur du cluster : 5641 octets, lisibles
```

Le pod lit les fichiers du nœud, dont `admin.conf` et `super-admin.conf` :
les clés d'**administrateur du cluster**. Un pod qui peut monter `hostPath`
peut donc, sur un nœud du control plane, prendre le cluster entier. En
écriture, il peut modifier le nœud. `hostPath` est réservé aux outils du
cluster (agents de journaux, de surveillance, pilotes de stockage), et les
règles de sécurité (chapitre IV.4) l'interdisent aux applications.

> [!NOTE]
> Les données d'un `hostPath` restent sur le nœud. Le pod recréé sur un autre
> nœud ne les retrouve pas : ce n'est pas un stockage pour une application.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter `sizeLimit: 40Mi` à l'`emptyDir` en mémoire, et recommencer
   l'écriture de 80 Mi. Le conteneur est-il tué ? Que dit `dd` ?
3. Changer l'étiquette `equipe` du pod `projete` (`kubectl label --overwrite`).
   Le fichier `etiquettes` suit-il ? Et une variable d'environnement
   déclarée par la downward API ?

La [page suivante](../acces/) regarde à qui appartiennent les fichiers d'un
volume, et combien de pods peuvent l'écrire.
