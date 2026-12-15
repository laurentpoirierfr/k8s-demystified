---
title: "V.8 Écrire un opérateur"
bookCollapseSection: true
weight: 8
---

# Chapitre V.8 — Écrire un opérateur

Argo CD, Flux, External Secrets, l'opérateur de Prometheus : la Partie V
s'est appuyée sur des **opérateurs** écrits par d'autres. Ce chapitre en
écrit un, en Go, pour la boutique : une ressource `Boutique` que Kubernetes
apprend à connaître, et un contrôleur qui en tire le ConfigMap, le
Deployment et le Service, et les garde conformes.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)). Le code est dans
[`exemples/operateur`](https://github.com/laurentpoirierfr/k8s-demystified/tree/main/exemples/operateur)
(controller-runtime 0.25), son image est construite par GitHub Actions
(`ghcr.io/laurentpoirierfr/boutique-operateur:0.1.0`). Le code Go lui-même,
pas à pas, est le sujet du livre [Go Demystified, chapitre
V.16](https://laurentpoirierfr.github.io/golang-demystified/docs/approfondissements/kubernetes/) ;
ce chapitre-ci regarde l'opérateur depuis Kubernetes.

## Le fil rouge : la boutique, décrite en quinze lignes

| Situation | Ce qu'il faut savoir |
|---|---|
| Apprendre le mot « Boutique » à Kubernetes | CRD, groupe et version, schéma OpenAPI, marqueurs |
| Refuser une Boutique fausse | validation par le serveur d'API, valeurs par défaut |
| Tirer les objets de la Boutique | contrôleur, `Reconcile`, `CreateOrUpdate`, idempotence |
| Défaire une modification à la main | `watch`, `Owns()`, file d'attente |
| Dire où en est la Boutique | `status`, `conditions`, événements |
| Supprimer proprement | `ownerReferences`, ramasse-miettes, finaliseur |
| Deux copies de l'opérateur | élection du chef, `Lease` |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Boutique avec 20 copies, ou sans Secret | refusée par le serveur d'API, sans opérateur |
| Une Boutique sans opérateur | enregistrée, et rien ne se passe |
| Boutique prête, après `kubectl apply` | 7 s (ConfigMap, Deployment, Service) |
| 5 copies à la main / Service supprimé | défait en 78 ms / recréé en 109 ms |
| Un réglage changé | empreinte changée, nouveau ReplicaSet |
| Droits de l'opérateur | ni Secrets, ni pods, ni suppression |
| Chef supprimé | relève en 16 à 18 s (bail de 15 s non rendu) |
| Boutique supprimée, opérateur arrêté | bloquée par le finaliseur ; partie 18 à 20 s après son retour, ses objets avec elle |

## Plan du chapitre

1. [Une ressource à soi](ressource/) : la CRD Boutique, sa validation, et
   pourquoi elle ne suffit pas.
2. [La boucle de réconciliation](reconcilier/) : comparer, rapprocher,
   défaire la dérive, publier le statut.
3. [Propriétaires, droits et finaliseur](cycle-de-vie/) : supprimer en
   cascade, des droits au plus juste, un seul chef, et quand écrire un
   opérateur.
