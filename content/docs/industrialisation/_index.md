---
title: "V. Industrialiser"
bookCollapseSection: true
weight: 5
---

# Partie V — Industrialiser

Déployer de façon reproductible, en production.

- **V.1** [Helm et Kustomize](helm-kustomize/) : paqueter l'application et décliner ses manifestes par environnement.
- **V.2** [Helmfile](helmfile/) : décrire dans un seul fichier tous les charts d'un environnement, leurs valeurs et leur ordre.
- **V.3** [CI/CD et GitOps](gitops/) : de la construction de l'image par GitHub Actions au déploiement par Argo CD, en GitOps.
- **V.4** [Cloud managé ou on-premise ?](cloud/) : EKS, AKS, GKE ou son propre cluster : ce que l'on délègue et ce que l'on garde.
- **V.5** [Secrets externes avec External Secrets Operator](external-secrets/) : garder les mots de passe dans Vault, hors de git, et les recopier en Secrets.
- **V.6** [Helmfile dans Argo CD](argocd-helmfile/) : faire lire un helmfile à Argo CD par un plugin, et ce que l'on y perd.
- **V.7** [Flux CD, l'autre GitOps](flux/) : le même GitOps par des contrôleurs, avec de vraies releases Helm ; Argo CD ou Flux.
- **V.8** [Écrire un opérateur](operateur/) : une ressource Boutique et son contrôleur en Go ; réconciliation, statut, finaliseur.
