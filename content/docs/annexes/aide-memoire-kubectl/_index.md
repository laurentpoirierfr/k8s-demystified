---
title: "B. Aide-mémoire kubectl"
bookCollapseSection: true
weight: 2
---

# Annexe B — Aide-mémoire kubectl

Les commandes du quotidien, rangées par question, à garder ouvertes à côté
du terminal. Le [chapitre IV.1](../../exploitation/kubectl/) les explique ;
cette annexe les résume. Chaque commande a été lancée dans le **labo
complet** ([annexe C.2](../labo-local/k8s-provisioner/)), sur la boutique du
[chapitre III.5](../../application/ressources/) ; les sorties sont dans les
pages.

Trois réflexes valent pour toutes les commandes :

- **`-n <espace>`** désigne l'espace de noms, **`-A`** tous ; sans eux,
  c'est l'espace du contexte, souvent `default`.
- **`-l clé=valeur`** choisit par étiquette ; la plupart des commandes
  l'acceptent (`get`, `logs`, `delete`…).
- **`kubectl <commande> --help`** donne les exemples officiels ;
  **`kubectl explain`** documente chaque champ.

## Plan de l'annexe

1. [Lire](lire/) : `get`, `describe`, `logs`, `events`, `top`, `explain`.
2. [Agir](agir/) : `diff`, `apply`, `scale`, `set`, `patch`, `rollout`,
   `delete`.
3. [Entrer, joindre, dépanner](entrer/) : `exec`, `cp`, `port-forward`,
   `debug`, `run`, contextes, `auth can-i`.
