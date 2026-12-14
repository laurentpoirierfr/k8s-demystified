---
title: "V.3 CI/CD et GitOps"
bookCollapseSection: true
weight: 3
---

# Chapitre V.3 — CI/CD et GitOps

La boutique sait se construire (sa chaîne GitHub Actions, depuis le premier
chapitre) et se décrire par environnement (chapitres V.1 et V.2). Reste à
relier les deux : qu'une nouvelle version, une fois publiée, arrive en
recette sans que personne ne lance de commande sur le cluster. Ce chapitre
sépare l'intégration continue du déploiement continu, et confie le second à
**Argo CD**, en **GitOps** : git décrit, le cluster suit.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), avec son Argo CD 3.6 et
son Gitea, qui héberge le dépôt de déploiement.

## Le fil rouge : la boutique livrée par git

| Situation | Ce qu'il faut savoir |
|---|---|
| Le code change : tester, construire, publier | GitHub Actions, image multi-architecture, tag de version |
| Déployer sans accès au cluster | dépôt de déploiement, Application Argo CD |
| Livrer vite après un commit | webhook, relecture périodique |
| Quelqu'un modifie le cluster à la main | `selfHeal`, `OutOfSync` |
| La nouvelle version casse tout | `git revert` |
| Un composant n'a plus lieu d'être | `prune` |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Publication de la boutique 0.4.0 | 5 min 39 s : tests 34 s, deux images 272 s |
| Image publiée | une liste : amd64 et arm64 ; `latest` = la même |
| Première synchronisation d'Argo CD | 35 s |
| Un commit, Argo CD prévenu | suivi en 6 s |
| Un commit, sans prévenir | suivi en 183 à 413 s |
| 3 copies à la main, sans `selfHeal` | `OutOfSync`, rien de corrigé |
| Le même, avec `selfHeal` | corrigé en 1 à 3 s |
| Image cassée, puis `git revert` | l'ancienne copie sert toujours ; réparé en 3 s |
| Fichier de la vitrine retiré de git | vitrine supprimée (`prune`) |

## Plan du chapitre

1. [De git à l'image](chaine/) : la chaîne d'intégration de la boutique.
2. [Argo CD : le dépôt décrit, le cluster suit](argocd/) : Application,
   synchronisation, webhook.
3. [Dérive, retour arrière, nettoyage](derive/) : `selfHeal`, `git revert`,
   `prune`.
