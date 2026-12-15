---
title: "V.7 Flux CD, l'autre GitOps"
bookCollapseSection: true
weight: 7
---

# Chapitre V.7 — Flux CD, l'autre GitOps

Les chapitres V.3 et V.6 ont fait du GitOps avec Argo CD. [Flux](https://fluxcd.io/flux/)
fait le même travail autrement : pas d'interface, des contrôleurs
spécialisés et des ressources Kubernetes. Ce chapitre redéploie la boutique
par Flux, d'abord par Kustomize, puis par de vraies releases Helm, et le
compare à Argo CD.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), avec son Gitea ;
[`flux.sh`](flux.sh) y installe Flux 2.10 par son manifeste, vérifié par son
empreinte, sans la ligne de commande `flux`.

## Le fil rouge : la boutique, déployée par Flux

| Situation | Ce qu'il faut savoir |
|---|---|
| Suivre un dépôt sans Argo CD | `GitRepository`, `Kustomization`, intervalle |
| Un commit, une dérive | réconciliation à intervalle, `reconcile.fluxcd.io/requestedAt` |
| Garder les releases Helm | `HelmRelease`, `dependsOn`, remédiation |
| Une mise à jour ratée | `helm rollback` automatique |
| Intervenir à la main | `spec.suspend` |
| Argo CD ou Flux ? | interface ou code, central ou par cluster |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Kustomization prête | 22 à 43 s |
| Commit appliqué, sans rien faire | 25 à 44 s (intervalle : 1 min) |
| Commit appliqué, Flux prévenu | 2 à 3 s |
| Dérive défaite | 58 à 62 s (Argo CD : 1 s) |
| Vitrine après la boutique (`dependsOn`) | créée une fois la boutique prête |
| Image inexistante | échec après 1 min, `Rollback to 2` |
| Dérive pendant la suspension | gardée ; défaite 2 s après la reprise |
| Mémoire : Argo CD du labo / Flux | 912 Mi / 226 Mi |

## Plan du chapitre

1. [Des contrôleurs et des ressources](controleurs/) : la source, la
   Kustomization, l'intervalle.
2. [HelmRelease : de vraies releases Helm](helm/) : `dependsOn`, historique
   et rollback.
3. [Argo CD ou Flux](choisir/) : suspendre, cohabiter, et choisir.
