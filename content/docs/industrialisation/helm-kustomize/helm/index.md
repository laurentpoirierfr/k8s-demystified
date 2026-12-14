---
title: "V.1.2 Helm : un chart pour la boutique"
weight: 2
---

# V.1.2 Helm : un chart pour la boutique

## Un paquet, des valeurs, une release

**Helm** est le gestionnaire de paquets de Kubernetes. Un paquet s'appelle
un **chart** : des **gabarits** de manifestes, des **valeurs** par défaut,
et une fiche d'identité (`Chart.yaml`). L'installer dans un cluster crée
une **release**, qui porte un nom, vit dans un espace de noms, et garde
l'historique de ses **révisions**. Les charts se partagent dans des
**dépôts**, ou des registres OCI comme celui de Traefik (chapitre III.3).

Là où Kustomize part de manifestes complets, Helm part de **gabarits** : des
manifestes à trous, remplis par les valeurs
([`boutique/templates/boutique.yaml`](boutique/templates/boutique.yaml)) :

```yaml
spec:
  replicas: {{ .Values.replicas }}
  template:
    metadata:
      annotations:
        # la configuration change : son empreinte aussi, les pods repartent
        {{- $fichier := print $.Template.BasePath "/configmap.yaml" }}
        {{- $config := include $fichier . }}
        checksum/config: {{ $config | sha256sum }}
    spec:
      containers:
        - name: boutique
          image: {{ include "boutique.image" . }}
```

Chaque environnement apporte ses valeurs
([`values-production.yaml`](values-production.yaml)), et `--set` en change
une à la volée. L'annotation `checksum/config` est la façon Helm de
résoudre le piège de la configuration (chapitre III.1.3) : l'empreinte de
la ConfigMap change avec elle, et les pods repartent.

![Le chart (Chart.yaml, gabarits, valeurs par défaut) et les valeurs d'un environnement donnent, par helm install ou upgrade, une release ; chaque révision est rangée dans un Secret](helm.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) vérifie le chart, l'installe en recette
dans le **labo complet**, change une valeur, revient en arrière, et
regarde où Helm range tout cela. Sortie complète :
[`resultats.txt`](resultats.txt).

**Ce que le chart produit** :

```text
== 1. Ce que le chart produit (helm template)
$ helm lint boutique -f values-recette.yaml
==> Linting boutique
[INFO] Chart.yaml: icon is recommended

$ helm template boutique boutique -f values-recette.yaml | grep '^kind:' \
    | sort | uniq -c
      1 kind: ConfigMap
      2 kind: Deployment
      1 kind: PersistentVolumeClaim
      1 kind: Secret
      2 kind: Service
$ helm template boutique boutique -f values-production.yaml | grep -E \
    'replicas:|image: ghcr|memory'
  replicas: 3
          image: ghcr.io/laurentpoirierfr/boutique:0.4.0
              memory: 256Mi
              memory: 128Mi
  replicas: 1
```

`helm lint` vérifie le chart ; `helm template` le rend **sans rien
appliquer** : on voit exactement ce que recevra le cluster, ici les trois
copies et la mémoire de la production.

**La recette, installée** :

```text
== 2. La recette, installée
$ helm install boutique boutique -n boutique-recette --create-namespace \
    -f values-recette.yaml --wait --timeout 5m
NAME: boutique
LAST DEPLOYED: Mon Dec 14 16:58:21 2026
NAMESPACE: boutique-recette
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
TEST SUITE: None
$ helm list -n boutique-recette -o json   (colonnes choisies)
  NAME      REVISION  CHART           APP VERSION
  boutique  1         boutique-0.1.0  0.4.0
  LOG_LEVEL : DEBUG
  boutique-567f7f9694-whl2c   2026-12-14T15:58:19Z
```

**Une valeur change, puis on revient** :

```text
== 3. Une valeur change, puis on revient
$ helm upgrade boutique boutique -n boutique-recette -f \
    values-recette.yaml --set logLevel=WARN --wait | head -1
Release "boutique" has been upgraded. Happy Helming!
  LOG_LEVEL : WARN
  boutique-567f7f9694-whl2c   2026-12-14T15:58:19Z
  boutique-cf67d7bdb-kmfxg    2026-12-14T15:58:56Z
$ helm rollback boutique 1 -n boutique-recette --wait
Rollback was a success! Happy Helming!
  LOG_LEVEL : DEBUG
$ helm history boutique -n boutique-recette -o json   (colonnes choisies)
  REVISION  STATUS      DESCRIPTION
  1         superseded  Install complete
  2         superseded  Upgrade complete
  3         deployed    Rollback to 1
```

`--set logLevel=WARN` crée la révision 2 : la ConfigMap change, son
empreinte aussi, et un nouveau pod part (on voit l'ancien et le nouveau
pendant la relève). `helm rollback boutique 1` **réapplique** la révision 1
sous un nouveau numéro, 3 : l'historique ne se réécrit pas, il s'allonge.

**Où Helm range ses releases** :

```text
== 4. Où Helm range ses releases
$ kubectl -n boutique-recette get secrets -l owner=helm
NAME                             TYPE                 DATA   AGE
sh.helm.release.v1.boutique.v1   helm.sh/release.v1   1      49s
sh.helm.release.v1.boutique.v2   helm.sh/release.v1   1      12s
sh.helm.release.v1.boutique.v3   helm.sh/release.v1   1      10s
$ kubectl -n boutique-recette get secret sh.helm.release.v1.boutique.v3 \
    -o jsonpath='{.data.release}' | base64 -d | base64 -d | gunzip | wc -c
12092
```

Helm n'a pas de serveur : chaque révision est un **Secret** de l'espace de
noms, qui contient, encodé et compressé, tout ce qu'il faut pour la
rejouer (le chart, les valeurs, les manifestes rendus) : 12 Ko ici. Qui
peut lire ces Secrets peut lire les valeurs, mots de passe compris (le
RBAC du chapitre IV.4.2).

> [!WARNING]
> `helm upgrade` repart des valeurs **par défaut** du chart, plus celles de
> la commande : une valeur passée par `--set` à l'installation et oubliée à
> la mise à jour disparaît. Les valeurs d'un environnement vivent dans un
> fichier versionné (`-f values-production.yaml`), pas dans l'historique du
> terminal.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Installer une seconde release, `boutique-bis`, dans le même espace de
   noms. Pourquoi ne heurte-t-elle pas la première ?
3. `helm get values boutique -n boutique-recette --revision 2` :
   retrouve-t-on la valeur passée par `--set` ?
