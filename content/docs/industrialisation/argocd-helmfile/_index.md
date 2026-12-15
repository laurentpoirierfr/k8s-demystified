---
title: "V.6 Helmfile dans Argo CD"
bookCollapseSection: true
weight: 6
---

# Chapitre V.6 — Helmfile dans Argo CD

Le chapitre V.2 décrivait un environnement en un fichier, avec Helmfile ;
le chapitre V.3 confiait le déploiement à Argo CD, en GitOps. Mais Argo CD
ne lit pas de helmfile. Ce chapitre les réunit par un **plugin** d'Argo CD,
installé dans le labo par l'[annexe F](../../annexes/argocd-helmfile/) :
le helmfile reste la description, Argo CD l'applique et le tient.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), avec son Argo CD et son
Gitea.

## Le fil rouge : le helmfile de la boutique, en GitOps

| Situation | Ce qu'il faut savoir |
|---|---|
| Argo CD ne lit pas de helmfile | plugin de gestion de configuration, conteneur annexe, `helmfile template` |
| La recette et la production | une Application par environnement, une variable du plugin |
| Une copie ajoutée à la main | `selfHeal`, ce que `helmfile apply` ne faisait pas |
| La vitrine doit attendre la boutique | `needs` perdu, vagues de synchronisation |
| Un commit casse le helmfile | `ComparisonError`, rien n'est appliqué, `git revert` |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Première synchronisation par le plugin | 36 à 135 s, chart de la vitrine compris |
| Releases Helm dans l'espace de noms | aucune (`helm list` vide) |
| Commit sur les valeurs de la recette | recette synchronisée ; production inchangée |
| Copie ajoutée à la main | défaite par `selfHeal` en 1 s |
| Boutique et vitrine (`needs`) | créées à la même seconde |
| Faute de frappe dans le helmfile | `Unknown`, `map has no entry for key`, cluster intact |

## Plan du chapitre

1. [Un plugin pour lire un helmfile](plugin/) : le conteneur annexe, et la
   première Application.
2. [Un dépôt, deux environnements](rendu/) : recette et production, et la
   dérive corrigée.
3. [Ce que l'on perd, ce que l'on gagne](limites/) : releases, ordre, rendu
   cassé, et les autres façons de faire.
