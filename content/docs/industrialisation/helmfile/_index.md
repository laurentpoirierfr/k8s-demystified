---
title: "V.2 Helmfile"
bookCollapseSection: true
weight: 2
---

# Chapitre V.2 — Helmfile

Le chapitre V.1 a paqueté la boutique en chart. Mais un environnement en
compte plusieurs : la boutique, sa vitrine, et autour d'elles les outils
de la plateforme, chacun à sa version, avec ses valeurs, dans un certain
ordre. **Helmfile** décrit tout cela dans un seul fichier versionné, et
amène le cluster à cet état en ne touchant qu'à ce qui change.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), avec Helmfile 1.8 et le
greffon helm-diff sur le poste, le chart de la boutique (chapitre
[V.1](../helm-kustomize/)) et `podinfo`, un chart public, comme vitrine.

## Le fil rouge : l'environnement de la boutique, en un fichier

| Situation | Ce qu'il faut savoir |
|---|---|
| La boutique et sa vitrine, dans le bon ordre | releases, `needs`, versions figées |
| Relancer le déploiement sans rien casser | `helmfile apply` : comparer, puis appliquer |
| Voir le changement avant de le faire | `helmfile diff`, `--detailed-exitcode` |
| Quelqu'un a modifié le cluster à la main | ce que voit le diff, et ce qu'il ne corrige pas |
| La même chose en recette et en production | environnements, valeurs, `.gotmpl` |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Premier `helmfile apply` (recette) | la boutique, puis la vitrine ; 37 s |
| Second `apply`, rien de changé | rien touché, aucune révision ; moins d'une seconde |
| Le bandeau change dans le fichier | `diff` : une ligne, code 2 ; `apply` : seule la vitrine |
| La vitrine passée à 3 copies à la main | `diff` : rien ; `--three-way-merge` : 3 → 1 ; `apply` : 3 restent |
| Recette et production, rendues | diffèrent par l'espace de noms, les copies, la mémoire, le stockage, le bandeau |
| `helmfile -e production destroy` | vitrine puis boutique ; l'espace de noms reste, vide |

## Plan du chapitre

1. [Un environnement en un fichier](fichier/) : releases, `needs`,
   `apply`.
2. [Voir avant de changer](diff/) : `helmfile diff`, et la dérive.
3. [Plusieurs environnements](environnements/) : environnements, valeurs,
   `destroy`.
