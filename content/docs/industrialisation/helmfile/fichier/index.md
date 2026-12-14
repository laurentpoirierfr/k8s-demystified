---
title: "V.2.1 Un environnement en un fichier"
weight: 1
---

# V.2.1 Un environnement en un fichier

## Plusieurs charts, un seul état voulu

Un environnement n'est jamais fait d'un seul chart. Autour de la boutique
tournent sa vitrine, son contrôleur d'entrée, cert-manager, les outils de
surveillance : chacun avec sa version, ses valeurs, et un ordre
d'installation. Les installer par une suite de `helm install` dans un
script, c'est perdre de vue ce qui doit tourner, et dans quel état.

**Helmfile** décrit tout l'environnement dans un **fichier déclaratif** :
la liste des **releases**, et pour chacune son chart, sa version, ses
valeurs et ce dont elle a besoin. Puis `helmfile apply` amène le cluster à
cet état, en ne touchant qu'à ce qui a changé : le modèle déclaratif du
chapitre II.2, appliqué aux charts.

```yaml
releases:
  - name: boutique
    namespace: boutique-{{ .Environment.Name }}
    createNamespace: true
    chart: ../helm-kustomize/helm/boutique
    values:
      - ../helm-kustomize/helm/values-{{ .Environment.Name }}.yaml
  - name: vitrine
    namespace: boutique-{{ .Environment.Name }}
    chart: oci://ghcr.io/stefanprodan/charts/podinfo
    version: 7.0.0                # un chart tiers : toujours une version figée
    needs:                        # installée après la boutique
      - boutique-{{ .Environment.Name }}/boutique
```

La boutique vient du chart de la V.1, par un chemin local ; la vitrine est
`podinfo`, un petit chart public tiré d'un registre OCI, à une version
**figée**. Le fichier ([`helmfile.yaml.gotmpl`](../helmfile.yaml.gotmpl))
se termine en `.gotmpl` : Helmfile le traite comme un gabarit, et
`{{ .Environment.Name }}` y prend le nom de l'environnement choisi
(page V.2.3).

![Le helmfile décrit les environnements et les releases, avec leur ordre ; helmfile apply n'installe ou ne met à jour que ce qui a changé](helmfile.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la recette dans le **labo
complet** par `helmfile apply`, deux fois, puis regarde le résultat.
Sortie complète : [`resultats.txt`](resultats.txt).

**Ce qu'il déclare, et ce qu'il produit** :

```text
== 1. Ce qu'il déclare, et ce qu'il produit
$ helmfile -e recette list --output json   (colonnes choisies)
  boutique  boutique-recette  ../helm-kustomize/helm/boutique            (local)
  vitrine   boutique-recette  oci://ghcr.io/stefanprodan/charts/podinfo  7.0.0
$ helmfile -e recette template --skip-tests 2>/dev/null | grep '^kind:' | \
    sort | uniq -c
      1 kind: ConfigMap
      3 kind: Deployment
      1 kind: PersistentVolumeClaim
      1 kind: Secret
      3 kind: Service
```

`helmfile list` dit ce qui est déclaré ; `helmfile template` rend toutes
les releases d'un coup, sans rien appliquer : 9 objets pour deux charts
(sans les tests de `podinfo`, écartés par `--skip-tests`).

**`helmfile apply`, une première fois** :

```text
== 2. helmfile apply, une première fois
$ helmfile -e recette apply
  Comparing release=boutique
  Comparing release=vitrine
  Upgrading release=boutique
  Upgrading release=vitrine
  NAME       VERSION  DURATION
  boutique   0.1.0    24s
  vitrine    7.0.0    12s
  (37 s)
```

Helmfile **compare** d'abord chaque release à ce qui est installé (par le
greffon `helm-diff`), puis installe, dans l'ordre que dictent les `needs` :
la boutique, et la vitrine une fois la boutique prête (`wait: true`).

**`helmfile apply`, une seconde fois, sans rien changer** :

```text
== 3. helmfile apply, une seconde fois, sans rien changer
$ helmfile -e recette apply
  Comparing release=boutique
  Comparing release=vitrine
  (0 s)
```

Rien n'a changé dans le fichier : Helmfile compare, ne trouve rien, et ne
touche à rien, en moins d'une seconde. Aucune révision de plus : c'est ce
qui permet de lancer `apply` à chaque commit, sans crainte.

**Dans le cluster** :

```text
== 4. Dans le cluster
$ helm list -n boutique-recette -o json   (colonnes choisies)
  boutique  révision 1   boutique-0.1.0   deployed
  vitrine   révision 1   podinfo-7.0.0    deployed
la vitrine affiche : Recette : rien n'est à vendre ici
la boutique répond : version 0.4.0
```

Deux releases Helm ordinaires, que `helm list` connaît : Helmfile pilote
Helm, il ne le remplace pas.

> [!NOTE]
> `helmfile sync` installe ou met à jour **toutes** les releases, sans
> comparer : chacune gagne une révision, même inchangée. `helmfile apply`,
> qui compare d'abord, est le geste du quotidien.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Retirer le `needs` de la vitrine, et relancer `helmfile apply` sur un
   environnement vide. Dans quel ordre les releases s'installent-elles ?
3. Ajouter au fichier la release de Traefik du chapitre III.3
   (`oci://ghcr.io/traefik/helm/traefik`, version 43.1.0, ses valeurs).
   Que dit `helmfile diff` ?
