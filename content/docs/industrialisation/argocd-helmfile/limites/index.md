---
title: "V.6.3 Ce que l'on perd, ce que l'on gagne"
weight: 3
---

# V.6.3 Ce que l'on perd, ce que l'on gagne

## Helmfile rend, Argo CD installe

Avec le plugin, Helmfile ne fait plus qu'une chose : **rendre** les
manifestes. Tout ce qu'il faisait en installant, avec Helm, disparaît :
l'ordre des `needs`, l'attente de chaque release (`wait`), les crochets de
Helm (*hooks*), l'historique des releases et `helm rollback`. Argo CD a ses
équivalents ; encore faut-il les connaître.

## La démonstration

Le script [`demo.sh`](demo.sh) déploie la recette dans le **labo complet**,
puis regarde l'ordre d'installation, un commit cassé et un retour en
arrière. Sortie complète : [`resultats.txt`](resultats.txt).

```text
boutique-recette : Synced, Healthy, révision bc28993
```

**needs : la vitrine attendait la boutique** :

```text
== 1. needs : la vitrine attendait la boutique
  9 objets suivis par l’Application, sans annotation sync-wave :
  une seule vague, appliquée d’un coup
  boutique         créé à 07:42:52
  vitrine-podinfo  créé à 07:42:52
  boutique prête à 07:44:57
```

Au chapitre V.2.1, `needs` faisait attendre la vitrine jusqu'à ce que la
boutique soit prête. Ici, les deux sont créées à la même seconde : Argo CD
applique tout le rendu en une vague, triée par sorte d'objet (espaces de
noms, puis ConfigMaps, Services, Deployments). Pour retrouver un ordre, il
faut des **vagues de synchronisation** : l'annotation
`argocd.argoproj.io/sync-wave` sur les objets de la vitrine, qu'Argo CD
n'applique qu'une fois la vague précédente saine. Les crochets de Helm
deviennent, eux, des crochets d'Argo CD (`argocd.argoproj.io/hook`), qu'Argo
CD traduit automatiquement pour les plus courants.

**Un commit casse le helmfile** :

```text
== 2. Un commit casse le helmfile
  boutique-recette : Unknown, Healthy, révision main
  ComparisonError : … map has no entry for key "copie"
  boutique 1/1
  boutique-postgres 1/1
  vitrine-podinfo 1/1
```

Une faute de frappe (`copie` pour `copies`) et le rendu échoue. Argo CD ne
sait plus ce que le dépôt demande : l'état passe à `Unknown`, l'erreur de
Helmfile s'affiche telle quelle, et **rien n'est appliqué**. Le cluster garde
le dernier rendu valide ; c'est une bonne nouvelle, à condition de
surveiller les erreurs de comparaison (une alerte sur les métriques
d'Argo CD, chapitre IV.3).

**Revenir en arrière : git revert** :

```text
== 3. Revenir en arrière : git revert
  historique des synchronisations (helm rollback n'a rien à défaire) :
  #0  révision bc28993  07:42:52
$ git log --oneline
  9569756 Revert "Vitrine : une faute de frappe"
  0c8a855 Vitrine : une faute de frappe
  bc28993 Boutique : le helmfile et son chart
  boutique-recette : Synced, Healthy, révision 9569756
  le commit cassé (0c8a855) n'a jamais été appliqué :
  #0  révision bc28993  07:42:52
```

Plus de `helm rollback` : il n'y a pas de release à remonter. Le retour en
arrière passe par git, comme au chapitre V.3.3 ; l'historique d'Argo CD ne
garde que les synchronisations réellement faites. Le commit cassé n'y figure
pas, et le `git revert` ne déclenche rien : son rendu est celui de
`80f034e`, déjà en place.

## Plugin, Helm natif, ou Flux

| Besoin | Le plugin helmfile | Une Application Helm par chart | Flux (chapitre V.7) |
|---|---|---|---|
| Garder le helmfile comme source | oui | non : une Application par release | non : une HelmRelease par release |
| Releases Helm, `helm list`, rollback | non | non (Argo CD rend aussi le chart) | oui |
| Ordre entre releases | vagues de synchronisation | vagues, ou une Application par vague | `dependsOn` |
| Dérive corrigée | oui (`selfHeal`) | oui | oui |
| Code tiers dans le repo-server | oui : l'image de Helmfile | non | non |

Le plugin convient à une équipe qui a déjà ses helmfiles et veut le GitOps
sans les réécrire. Une équipe qui part de zéro écrira plutôt une Application
par chart, ou un ApplicationSet : moins de pièces, rien à installer dans
Argo CD. Et une équipe qui tient aux releases Helm regardera Flux.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter au helmfile, pour la vitrine, l'annotation
   `argocd.argoproj.io/sync-wave: "1"` (par un `strategicMergePatches` de
   Helmfile) : la vitrine attend-elle la boutique ?
3. Pousser un commit cassé, puis un commit valide par-dessus, sans revert.
   Que garde l'historique d'Argo CD ?

## Ce qu'il faut retenir du chapitre

- **Argo CD ne lit que des manifestes, Kustomize et Helm** ; pour le reste,
  un plugin : un conteneur annexe du repo-server qui rend les manifestes
  (`helmfile template`) (V.6.1).
- **L'environnement est une variable de l'Application** : une Application
  par environnement, sur le même dépôt ; un commit ne touche que les
  environnements dont le rendu change (V.6.2).
- **On garde le helmfile pour décrire, Argo CD pour tenir** : la dérive que
  `helmfile apply` laissait passer est défaite en une seconde (V.6.2).
- **Helm n'installe plus rien** : pas de release, pas de `helm rollback`, et
  `needs` devient des vagues de synchronisation (V.6.3).
- **Un helmfile cassé n'est pas appliqué** : l'Application passe à
  `Unknown`, le cluster garde le dernier rendu valide, et l'on revient par
  `git revert` (V.6.3).

Le chapitre V.7 refait ce chemin avec **Flux**, l'autre outil de GitOps, qui
installe de vraies releases Helm.
