---
title: "V.1.3 version et appVersion"
weight: 3
---

# V.1.3 `version` et `appVersion`

## Deux numéros dans un chart

Le `Chart.yaml` de la boutique porte deux numéros
([`../helm/boutique/Chart.yaml`](../helm/boutique/Chart.yaml)) :

```yaml
version: 0.1.0          # la version du chart : le paquet (SemVer, obligatoire)
appVersion: "0.4.0"     # la version de l'application installée, en principe
```

- **`version`** versionne le **paquet** : les gabarits, les valeurs par
  défaut. Elle est obligatoire, au format SemVer, et c'est elle qu'on
  demande à l'installation (`--version`).
- **`appVersion`** dit quelle version de l'**application** le chart
  installe. Elle est facultative, en texte libre, et **ne commande rien** à
  elle seule. Mais tout le monde la lit : la colonne `APP VERSION` de `helm
  list` et d'Argo CD, l'étiquette `app.kubernetes.io/version` du gabarit de
  `helm create`, et, le plus souvent, le **tag de l'image** par défaut
  (`.Values.image.tag | default .Chart.AppVersion`).

Les deux évoluent séparément : un correctif du chart (une sonde, une
étiquette) change la `version` sans toucher l'application ; une nouvelle
image change l'`appVersion`, et donc la `version` du paquet.

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique par son chart dans le
**labo complet**, de trois façons, et demande à chacun quelle version
tourne : `helm list`, l'étiquette du pod, l'image, et la boutique
elle-même, qui renvoie sa version. Sortie complète :
[`resultats.txt`](resultats.txt).

**Le chart, installé tel quel** :

```text
== 1. Le chart, installé tel quel
$ helm show chart ../helm/boutique | grep -E '^(name|version|appVersion)'
appVersion: 0.4.0
name: boutique
version: 0.1.0
$ helm install boutique ../helm/boutique -n boutique-versions --wait \
    --timeout 5m | head -1
NAME: boutique
  helm list            : chart boutique-0.1.0, APP VERSION 0.4.0
  étiquette du pod     : app.kubernetes.io/version=0.4.0
  image en service     : boutique:0.4.0
  la boutique répond   : version 0.4.0
```

Tous d'accord : l'image prend l'`appVersion`, 0.4.0.

**Un tag forcé dans les valeurs** :

```text
== 2. Un tag forcé dans les valeurs
$ helm upgrade boutique ../helm/boutique -n boutique-versions --set \
    image.tag=0.3.0 --wait | head -1
Release "boutique" has been upgraded. Happy Helming!
  helm list            : chart boutique-0.1.0, APP VERSION 0.4.0
  étiquette du pod     : app.kubernetes.io/version=0.4.0
  image en service     : boutique:0.3.0
  la boutique répond   : version 0.3.0
```

Le geste est courant : `--set image.tag=0.3.0` pour revenir vite à la
version d'avant, ou pour essayer une image. Le résultat : `helm list` et
l'étiquette du pod annoncent **0.4.0**, l'image et la boutique disent
**0.3.0**. Le tableau de bord d'Argo CD, l'inventaire tiré des étiquettes,
la personne d'astreinte qui lit `helm list` : tous **se trompent**, sans
qu'aucun outil ne signale rien. `appVersion` ne décrit que le chart, pas ce
qui tourne.

**Une version et une appVersion choisies** :

```text
== 3. Une version et une appVersion choisies (helm package)
$ helm package ../helm/boutique --version 0.2.0 --app-version 0.3.0 -d \
    $tmp
Successfully packaged chart and saved it to: $tmp/boutique-0.2.0.tgz
$ helm show chart $tmp/boutique-0.2.0.tgz | grep -E \
    '^(version|appVersion)'
appVersion: 0.3.0
version: 0.2.0
$ helm upgrade boutique $tmp/boutique-0.2.0.tgz -n boutique-versions \
    --wait | head -1
Release "boutique" has been upgraded. Happy Helming!
  helm list            : chart boutique-0.2.0, APP VERSION 0.3.0
  étiquette du pod     : app.kubernetes.io/version=0.3.0
  image en service     : boutique:0.3.0
  la boutique répond   : version 0.3.0
```

`helm package --version --app-version` fabrique le paquet avec les deux
numéros choisis au moment de la construction, sans modifier le
`Chart.yaml` du dépôt. Installé **sans** forcer le tag, il remet tout le
monde d'accord. C'est le geste d'une chaîne d'intégration (chapitre V.3) :
chaque image construite donne un paquet dont l'`appVersion` est ce tag.

**La charte de Traefik** :

```text
== 4. La charte de Traefik, installée au chapitre III.3
$ helm list -n traefik -o json   (colonnes choisies)
  chart traefik-43.1.0, APP VERSION v3.8.0
  image en service : docker.io/traefik:v3.8.0
```

L'exemple vient d'un vrai chart. Le jour où le chapitre III.3 l'a
installée, la charte Traefik 43.1.0 annonçait `appVersion: v3.8.0`, alors
que Traefik venait de publier la v3.8.1 : la charte suit son propre
rythme. Sans tag forcé, c'est bien la v3.8.0 qui tourne, et `helm list`
dit vrai. Pour la v3.8.1, deux chemins : attendre la charte suivante, ou
forcer le tag, et `helm list` mentirait à son tour.

## La règle

- Ne pas forcer le tag d'image dans les valeurs d'un environnement : le
  porter dans le paquet (`--app-version`), et changer de **paquet**.
- Si l'on doit forcer (un correctif urgent), le dire ailleurs : une
  annotation, le message de commit, le ticket. `helm list` ne le saura pas.
- Pour savoir ce qui tourne vraiment, lire l'**image** des pods (chapitre
  IV.1.1), ou demander à l'application (son point `/version`, ses
  métriques).

## Helm ou Kustomize ?

| | Kustomize | Helm |
|---|---|---|
| Le point de départ | des manifestes complets | des gabarits et des valeurs |
| Variation par environnement | déclinaisons, patches | fichiers de valeurs, `--set` |
| Lisibilité | chaque fichier est un manifeste valide | il faut rendre pour voir (`helm template`) |
| Distribution | un dossier, un dépôt git | un paquet versionné, un registre |
| Historique, retour en arrière | celui de git | révisions de la release, `helm rollback` |
| Usage typique | ses propres applications | les outils des autres (Traefik, cert-manager…) |

Les deux se combinent : installer un chart tiers par Helm, et ajuster ses
manifestes par Kustomize (`helm template … | kubectl kustomize`, ou le
champ `helmCharts` de Kustomize). Et Argo CD (chapitre V.3) sait lire l'un
comme l'autre.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Modifier le gabarit pour que l'étiquette `app.kubernetes.io/version`
   prenne le tag **réel** de l'image. Que dit `helm list`, avec un tag
   forcé ?
3. `helm show chart oci://ghcr.io/traefik/helm/traefik --version 43.1.0` :
   retrouver l'`appVersion`, puis chercher la dernière version de la
   charte. Quelle `appVersion` annonce-t-elle ?

## Ce qu'il faut retenir du chapitre

- **Kustomize décline une base** par des déclinaisons qui ne disent que ce
  qui change ; chaque fichier reste un manifeste lisible (V.1.1).
- **Une ConfigMap générée prend un nom calculé sur son contenu** : une
  valeur change, le pod repart. Le piège du III.1.3 est résolu ; Helm y
  arrive par l'annotation `checksum/config`.
- **Helm paquète** : un chart (gabarits, valeurs, `Chart.yaml`), une release
  par installation, une révision par changement, rangée dans un Secret ;
  `rollback` ajoute une révision, il n'efface rien (V.1.2).
- **`version` versionne le chart, `appVersion` l'application**, en principe :
  avec un tag forcé, `helm list` et l'étiquette annoncent 0.4.0 quand 0.3.0
  tourne (V.1.3).
- **Porter la version de l'application dans le paquet**
  (`helm package --app-version`), pas dans les valeurs ; et, pour savoir ce
  qui tourne, lire l'image des pods.

Le chapitre V.2 décrit en un seul fichier tous les charts d'un
environnement : Helmfile.
