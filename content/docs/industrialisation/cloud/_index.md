---
title: "V.4 Cloud managé ou on-premise ?"
bookCollapseSection: true
weight: 4
---

# Chapitre V.4 — Cloud managé ou on-premise ?

Jusqu'ici, la boutique a tourné dans un cluster que l'on a monté soi-même :
le labo complet, quatre VM et kubeadm. En production, beaucoup d'équipes
louent plutôt un cluster **managé** : **EKS** chez AWS, **AKS** chez Azure,
**GKE** chez Google. Ce chapitre dit ce que l'on délègue alors, ce qui
change dans les manifestes de la boutique, et ce qui reste à faire.

Aucun cluster de cloud n'est créé : un vrai cluster coûte et demande un
compte par cloud. Les démonstrations tournent dans le **labo complet**
([annexe C.2](../../annexes/labo-local/k8s-provisioner/)) : elles montrent ce
que l'on y fait soi-même, et ce que devient la boutique décrite pour les
trois clouds quand aucun cloud n'est là pour y répondre. Les prix et les
noms des offres sont ceux des pages des fournisseurs en décembre 2026.

## Le fil rouge : la boutique quitte le labo

| Situation | Ce qu'il faut savoir |
|---|---|
| Qui garde etcd et le serveur d'API ? | plan de contrôle managé |
| Les certificats, les mises à jour | ce que kubeadm demande, ce que le cloud fait |
| Un volume pour PostgreSQL | `StorageClass` et pilote CSI du cloud |
| Une adresse publique | `LoadBalancer`, annotations, classe d'Ingress |
| Lire un secret du cloud sans mot de passe | IRSA, Pod Identity, Workload Identity |
| Combien ça coûte, que reste-t-il à faire ? | frais du plan de contrôle, inventaire du labo |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Plan de contrôle du labo | 4 pods statiques, 597 Mo de données d'etcd |
| Certificats du plan de contrôle | 11, valables un an |
| Mise à jour proposée par kubeadm | 1.37.3 → 1.37.4, plan de contrôle puis kubelets |
| Boutique décrite pour EKS, AKS, GKE | acceptée par l'API du labo |
| Volumes, Ingress des trois clouds | en attente, sans adresse : aucun contrôleur |
| Identité des pods | rien d'injecté hors du cloud |
| Mémoire du labo reprise par un cloud | 40 % (28 % plan de contrôle, 12 % modules) |
| Reste à vous | 59 pods sur 86, 60 % de la mémoire |

## Plan du chapitre

1. [Ce que l'on délègue](delegue/) : le plan de contrôle, ses certificats,
   ses mises à jour, et qui fait quoi sur les trois clouds.
2. [La boutique sur EKS, AKS et GKE](trois-clouds/) : stockage,
   LoadBalancer, Ingress et identité, ce qui change d'un cloud à l'autre.
3. [Managé ou on-premise ?](choisir/) : ce qui reste à vous, les coûts, et
   comment choisir.
