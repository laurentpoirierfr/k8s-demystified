---
title: "V.7.3 Argo CD ou Flux"
weight: 3
---

# V.7.3 Argo CD ou Flux

## Suspendre, le temps d'une intervention

Un outil GitOps défait toute modification à la main : c'est sa raison
d'être, et c'est gênant pendant un incident, quand on veut augmenter les
copies tout de suite, sans attendre une revue de code. Les deux outils ont
un interrupteur : `spec.suspend` pour une Kustomization ou une HelmRelease
de Flux (ce que font `flux suspend` et `flux resume`), la synchronisation
automatique pour une Application d'Argo CD.

## La démonstration

Le script [`demo.sh`](demo.sh) suspend Flux sur la recette, change le
nombre de copies à la main, reprend, puis compare Argo CD et Flux dans le
**labo complet**. Sortie complète : [`resultats.txt`](resultats.txt).

```text
boutique-recette : Ready=True (ReconciliationSucceeded), révision b92a353
```

**Suspendre Flux sur la recette** :

```text
== 1. Suspendre Flux sur la recette
  spec.suspend : true
$ kubectl -n boutique-recette scale deployment boutique --replicas=3
  90 s plus tard (intervalle : 1 min) : 3 copies
```

**Reprendre** :

```text
== 2. Reprendre
  remise à 1 copie 2 s après la reprise
```

Suspendue, la Kustomization laisse passer une réconciliation et demie sans
rien toucher. À la reprise, Flux réconcilie aussitôt : la dérive est
défaite en deux secondes. Une suspension oubliée est un piège : le cluster
ne suit plus git, sans bruit ; une alerte sur les objets suspendus s'impose.

**Argo CD et Flux, côte à côte** :

```text
== 3. Argo CD et Flux, côte à côte
  argocd : pods 7, mémoire utilisée 912 Mi
  flux-system : pods 7, mémoire utilisée 226 Mi
  objets suivis : 0 Application d'Argo CD, 1 objet de Flux
```

Les deux tournent dans le même cluster sans se gêner, tant qu'ils ne gèrent
pas les mêmes objets. Flux consomme ici quatre fois moins de mémoire, mais
la comparaison est inégale : l'Argo CD du labo porte une interface web,
l'authentification unique par Keycloak, et le plugin Helmfile de la V.6.

## Argo CD ou Flux : lequel choisir

| | Argo CD | Flux |
|---|---|---|
| Forme | une application, avec interface web et SSO | des contrôleurs et des ressources, sans interface |
| L'objet central | `Application` (ou `ApplicationSet`) | source, puis `Kustomization` ou `HelmRelease` |
| Charts Helm | rendus par Argo CD, sans release | installés par Helm : releases, historique, rollback |
| Ordre | vagues de synchronisation | `dependsOn` |
| Dérive | corrigée dès qu'elle est vue (`selfHeal`) | corrigée à l'intervalle suivant |
| Plusieurs clusters | un Argo CD central qui pilote les autres | un Flux par cluster, qui tire son dépôt |
| Images | Argo CD Image Updater, à part | contrôleurs d'images inclus |
| Pour qui | les équipes qui veulent voir et cliquer | les plateformes qui veulent tout en code |

Les cas d'usage :

- **Une équipe applicative qui découvre le GitOps** : Argo CD. Son
  interface montre l'arbre des objets, l'écart avec git, l'historique ; on
  comprend ce qui se passe sans connaître les CRD.
- **Une plateforme de nombreux clusters, gérés en code** : Flux. Chaque
  cluster tire sa configuration ; il n'y a pas de point central à protéger
  ni à faire tenir.
- **Des charts Helm avec des crochets, des tests, des rollbacks** : Flux,
  qui garde Helm entier ; ou Argo CD, en acceptant qu'il traduise les
  crochets.
- **Les deux** : cela arrive (Flux pour la plateforme, Argo CD pour les
  équipes). La règle est stricte : jamais les mêmes objets sous deux
  outils, ils se les disputeraient.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Suspendre la HelmRelease de la vitrine, et pousser un commit qui change
   ses valeurs. Que dit `kubectl -n flux-system get helmreleases` ?
3. Créer une Application d'Argo CD et une Kustomization de Flux sur le même
   dossier, le même espace de noms. Que se passe-t-il quand les deux
   appliquent ?

## Ce qu'il faut retenir du chapitre

- **Flux, ce sont des contrôleurs et des ressources** : une source
  (`GitRepository`, `OCIRepository`), puis une `Kustomization` ou une
  `HelmRelease` ; pas d'interface, tout passe par `kubectl` (V.7.1).
- **Flux réconcilie à intervalle** : un commit est appliqué en moins de deux
  minutes, en 2 à 3 s si on le prévient ; la dérive est défaite à
  l'intervalle suivant, pas dans la seconde (V.7.1).
- **HelmRelease garde Helm entier** : de vraies releases, `dependsOn` pour
  l'ordre, et `helm rollback` automatique quand une mise à jour échoue
  (V.7.2).
- **Suspendre est un interrupteur** pour intervenir à la main ; à la
  reprise, Flux défait la dérive aussitôt (V.7.3).
- **Argo CD pour voir, Flux pour tout coder** ; les deux peuvent cohabiter,
  jamais sur les mêmes objets (V.7.3).
