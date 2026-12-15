---
title: "V.7.2 HelmRelease : de vraies releases Helm"
weight: 2
---

# V.7.2 HelmRelease : de vraies releases Helm

## Helm, installé par un contrôleur

Le chapitre V.6 a montré ce qu'on perd quand Argo CD lit un helmfile : Argo
CD rend les charts et applique des objets, Helm n'installe rien. Flux fait
l'inverse : son **helm-controller** est un Helm qui tourne dans le cluster.
Une **HelmRelease** décrit une release, son chart, ses valeurs ; le
contrôleur fait `helm install`, `helm upgrade` et, au besoin,
`helm rollback`. Les releases existent, avec leur historique.

Le helmfile du chapitre V.2 devient trois objets
([`helmreleases.yaml`](../helmreleases.yaml)) : une source OCI pour le chart
de podinfo, et une HelmRelease par release. L'ordre des `needs` devient un
`dependsOn` :

```yaml
kind: HelmRelease
metadata:
  name: vitrine
spec:
  dependsOn:                      # installée une fois la boutique prête
    - name: boutique
  chartRef:
    kind: OCIRepository
    name: podinfo
```

Pour la boutique, le chart est dans le dépôt, avec les valeurs de la
recette, et une **remédiation** en cas d'échec :

```yaml
  chart:
    spec:
      chart: ./helm/boutique      # le chart, dans le dépôt
      reconcileStrategy: Revision # un nouveau commit : un nouveau chart
      valuesFiles:
        - ./helm/boutique/values.yaml
        - ./helm/values-recette.yaml
  timeout: 1m                     # au-delà, la mise à jour a échoué
  upgrade:
    remediation:                  # une mise à jour ratée…
      strategy: rollback          # … est défaite par helm rollback…
      retries: 1                  # … puis retentée une fois
```

> [!NOTE]
> `reconcileStrategy: Revision` ajoute le commit à la version du chart
> (`0.1.0+3fd49ed63b8d.1`). Le chart du chapitre V.1 recopiait cette version
> dans une étiquette, où le `+` est interdit : la première installation a
> échoué (`a valid label must … consist of alphanumeric characters`). Le
> chart remplace désormais `+` par `_`, comme le fait `helm create`.

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique et la vitrine par Flux
dans le **labo complet**, puis pousse deux commits : un bon, un mauvais.
Sortie complète : [`resultats.txt`](resultats.txt).

**La boutique et la vitrine en HelmRelease** :

```text
== 1. La boutique et la vitrine en HelmRelease
  boutique : Ready=True (InstallSucceeded), chart 0.1.0+91bf4c35f610.1
  vitrine  : Ready=True (InstallSucceeded), chart 7.0.0+775196d6177d ; 69 s
  boutique         créé à 08:20:01
  vitrine-podinfo  créé à 08:21:02
  boutique prête à 08:20:34
$ helm list -n boutique-recette
  boutique  révision 1, deployed, boutique-0.1.0+91bf4c35f610.1
  vitrine   révision 1, deployed, podinfo-7.0.0+775196d6177d
```

`dependsOn` fait ce que faisait `needs` et que le plugin de la V.6 perdait :
la vitrine n'est créée qu'une fois la boutique prête. Et `helm list` montre
deux vraies releases, que Helm sait lire, comparer et défaire.

**Un commit change les valeurs de la recette** :

```text
== 2. Un commit change les valeurs de la recette
  LOG_LEVEL : WARN
  RÉVISION  STATUT            DESCRIPTION
  1         superseded        Install complete
  2         deployed          Upgrade complete
```

Un commit, une révision de la release : l'historique de Helm suit celui de
git.

**Un commit casse l'image** :

```text
== 3. Un commit casse l'image
  79 s après le push :
  Ready=False (RollbackSucceeded), chart 0.1.0+4b3c75892917.1
  RÉVISION  STATUT            DESCRIPTION
  1         superseded        Install complete
  2         superseded        Upgrade complete
  3         failed            Upgrade "boutique" failed: timeout waiting for
  4         deployed          Rollback to 2
  image en place : ghcr.io/laurentpoirierfr/boutique:0.4.0
  boutique-555fd4bffb-b4pfx 1/1 Running
```

La mise à jour attend que la boutique soit prête ; au bout d'une minute
(`timeout`), Helm la déclare échouée, et Flux la défait par `helm rollback`
vers la révision 2. La copie en place n'a jamais cessé de servir. La
HelmRelease reste `Ready=False` : le dépôt demande toujours une image qui
n'existe pas, et Flux retentera une fois avant d'abandonner. Il faut, comme
avec Argo CD, corriger le dépôt (V.3.3, `git revert`).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Retirer `dependsOn` de la vitrine. Dans quel ordre les releases sont-elles
   installées ?
3. Lancer `helm rollback boutique 1` à la main. Que fait Flux à la
   réconciliation suivante ?
