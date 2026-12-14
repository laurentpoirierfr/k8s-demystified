---
title: "V.2.3 Plusieurs environnements"
weight: 3
---

# V.2.3 Plusieurs environnements

## Un fichier, des environnements

Le même helmfile décrit la recette et la production. Ses
**environnements** apportent chacun leurs valeurs
([`environnements/production.yaml`](../environnements/production.yaml)) :

```yaml
environments:
  recette:
    values: [environnements/recette.yaml]
  production:
    values: [environnements/production.yaml]
```

Le gabarit s'en sert partout : `{{ .Environment.Name }}` pour l'espace
de noms et le fichier de valeurs de la boutique (ceux de la V.1),
`{{ .Values.vitrine.copies }}` et `{{ .Values.vitrine.bandeau }}` pour
la vitrine. `helmfile -e production apply` installe la production ; rien
d'autre ne change.

## La démonstration

Le script [`demo.sh`](demo.sh) compare les deux environnements avant tout
déploiement, les installe dans le **labo complet**, puis détruit la
production. Sortie complète : [`resultats.txt`](resultats.txt).

**Ce qui distingue les deux environnements** :

```text
== 1. Ce qui distingue les deux environnements
$ diff <(helmfile -e recette template) <(helmfile -e production template)
  (×1) <   LOG_LEVEL: "DEBUG"
  (×1) <               memory: 128Mi
  (×1) <               memory: 64Mi
  (×2) <   namespace: "boutique-recette"
  (×1) <   PANNES_SIMULEES: "oui"
  (×2) <   replicas: 1
  (×1) <       storage: 1Gi
  (×1) <             value: "Recette : rien n'est à vendre ici"
  (×1) >   LOG_LEVEL: "INFO"
  (×1) >               memory: 128Mi
  (×1) >               memory: 256Mi
  (×2) >   namespace: "boutique-production"
  (×1) >   replicas: 2
  (×1) >   replicas: 3
  (×1) >       storage: 5Gi
  (×1) >             value: "Soldes d'hiver, -20 % sur les moulins"
```

Le rendu des deux environnements diffère par une poignée de lignes :
l'espace de noms, les copies (1 contre 3 pour la boutique, 1 contre 2 pour
la vitrine), la mémoire, le stockage, le journal, le bandeau. Tout le reste
est identique, parce qu'il vient du même fichier : ce qui a tourné en
recette est ce qui tournera en production.

**Les deux, installés** :

```text
== 2. Les deux, installés
$ helmfile -e recette apply   (40 s)
$ helmfile -e production apply   (47 s)
  boutique-production  boutique  boutique-0.1.0  révision 1
  boutique-production  vitrine   podinfo-7.0.0   révision 1
  boutique-recette     boutique  boutique-0.1.0  révision 1
  boutique-recette     vitrine   podinfo-7.0.0   révision 1
  boutique-recette, copies prêtes : boutique 1, vitrine 1
  boutique-production, copies prêtes : boutique 3, vitrine 2
```

**`helmfile -e production destroy`** :

```text
== 3. helmfile -e production destroy
  Deleting vitrine
  release "vitrine" uninstalled
  Deleting boutique
  release "boutique" uninstalled
  boutique-recette     boutique  boutique-0.1.0  révision 1
  boutique-recette     vitrine   podinfo-7.0.0   révision 1
  l'espace de noms boutique-production : Active
  ce qu'il contient encore (hors objets posés par Kubernetes et Istio) :
    (rien)
```

`destroy` désinstalle les releases dans l'ordre **inverse** des `needs` :
la vitrine d'abord, puis la boutique. La recette n'est pas touchée.
L'espace de noms, créé par Helmfile (`createNamespace`), reste, vide : la
réclamation de PostgreSQL, créée par le chart, est partie avec la release,
et ses données avec elle (chapitre III.2).

## Helmfile, et après

Helmfile répond à « que doit-il tourner, et dans quel état ? » par un
fichier versionné, et applique cet état **à la demande**, depuis un poste
ou une chaîne d'intégration. Il ne surveille pas le cluster entre deux
`apply` (page V.2.2). Argo CD (chapitre V.3) reprend la même idée, un dépôt
qui décrit l'état voulu, mais l'applique **en continu**, depuis le
cluster ; il sait d'ailleurs lire des charts Helm et des déclinaisons
Kustomize.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter un environnement `preproduction`, avec ses valeurs. Combien de
   lignes faut-il, et dans quels fichiers ?
3. Ajouter à la release de la boutique `installed: {{ ne .Environment.Name
   "production" }}`. Que fait `helmfile -e production apply` ?

## Ce qu'il faut retenir du chapitre

- **Un helmfile décrit un environnement entier** : ses releases, leurs
  charts, leurs versions figées, leurs valeurs, leur ordre (`needs`) (V.2.1).
- **`helmfile apply` compare, puis n'applique que ce qui a changé** : un
  second `apply` sans changement ne fait rien, sans révision de plus.
- **`helmfile diff` montre le changement avant de le faire**, ligne par
  ligne ; `--detailed-exitcode` le dit à un script (V.2.2).
- **Le diff ordinaire ne voit pas le cluster** : une modification à la main
  lui échappe ; `--three-way-merge` la voit, mais l'`apply` ne la corrige
  pas.
- **Un fichier, plusieurs environnements** : ce qui les distingue tient en
  quelques valeurs ; `destroy` défait dans l'ordre inverse, et laisse
  l'espace de noms (V.2.3).

Le chapitre V.3 confie ce travail à un outil qui surveille sans cesse :
Argo CD, en GitOps.
