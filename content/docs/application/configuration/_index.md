---
title: "III.1 ConfigMaps et Secrets"
bookCollapseSection: true
weight: 1
---

# Chapitre III.1 — ConfigMaps et Secrets

Une image se construit une fois et tourne partout : en développement, en
recette, en production. Ce qui change d'un endroit à l'autre (l'adresse de la
base, un délai, un texte, un mot de passe) n'a donc rien à faire dedans.
Kubernetes range la configuration dans des **ConfigMaps**, et les données
sensibles dans des **Secrets**. Ce chapitre les fait entrer dans les pods,
regarde ce qui se passe quand ils changent, et mesure ce qu'un Secret protège
vraiment.

C'est le premier chapitre sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)) : un cluster kubeadm qui
chiffre ses Secrets avec Vault, à comparer avec le labo léger.

## Le fil rouge : sortir le mot de passe de la base des manifestes

Jusqu'ici, les manifestes de la boutique écrivaient le mot de passe de
PostgreSQL en clair, avec un commentaire « provisoire, voir III.1 ». On y est.
La boutique passe aussi en vitrine un bandeau promotionnel, que le marketing
change souvent.

| Situation | Ce qu'il faut savoir |
|---|---|
| L'adresse de la base change d'un environnement à l'autre | comment un pod reçoit sa configuration |
| Le marketing change le bandeau | quand les pods déjà lancés le voient, et s'ils le voient |
| Le mot de passe de la base | qui peut le lire, et où il est stocké en clair |
| On change la configuration en production | comment la faire prendre sans surprise, et revenir en arrière |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Fichier monté depuis un ConfigMap modifié | à jour dans le pod en 76 à 84 s |
| Variable d'environnement, fichier monté par `subPath` | jamais mis à jour avant un redémarrage du pod |
| Un Secret lu par l'API | du base64 : `base64 -d`, et le mot de passe est lisible |
| Compte qui peut seulement créer des pods | lit le mot de passe, par un pod qui l'affiche |
| Le Secret dans etcd | en clair dans le labo léger ; chiffré par Vault dans le labo complet |
| ConfigMap généré par Kustomize, contenu changé | nouveau nom, mise à jour progressive en 6 s |

## Plan du chapitre

1. [La configuration hors de l'image](configmap/) : le ConfigMap, en
   variables ou en fichiers, et ce que voit un pod quand il change.
2. [Ce que protège un Secret](secret/) : base64, droits d'accès, et
   chiffrement dans etcd.
3. [Changer la configuration sans surprise](changement/) : ConfigMaps
   immuables et noms à empreinte.
