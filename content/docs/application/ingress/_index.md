---
title: "III.3 Ingress et exposition vers l'extérieur"
bookCollapseSection: true
weight: 3
---

# Chapitre III.3 — Ingress et exposition vers l'extérieur

Jusqu'ici, la boutique ne répondait qu'à l'intérieur du cluster, ou par un
`kubectl port-forward`. Un vrai client tape un **nom**, en **HTTPS**, et
s'attend à tomber sur la boutique, pas sur la vitrine ni sur le Grafana de
l'équipe d'à côté. Ce chapitre expose la boutique au monde : une adresse
partagée par plusieurs applications, un certificat qui se renouvelle seul, et
la **Gateway API**, qui succède à l'Ingress.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)) : MetalLB y donne de vraies
adresses (192.168.56.200 à 250), cert-manager y signe des certificats avec
l'autorité du labo, et external-dns y publie les noms `*.lab.internal`.

## Le contrôleur : Traefik

Un Ingress n'est qu'une **règle** : il faut un **contrôleur** qui la lise et
reçoive le trafic. Le plus répandu, ingress-nginx, a été **retiré** par le
projet Kubernetes : plus de mises à jour depuis mars 2026, dépôt archivé.
Le livre retient **Traefik** (v3.8, par sa charte Helm 43.1.0), qui sait lire
les Ingress comme la Gateway API. Le script [`traefik.sh`](traefik.sh)
l'installe avec ses valeurs ([`traefik-valeurs.yaml`](traefik-valeurs.yaml)),
et les trois démonstrations l'appellent ; le chapitre III.7 le détaillera.

## Le fil rouge : `https://boutique.lab.internal/`

| Situation | Ce qu'il faut savoir |
|---|---|
| La boutique doit répondre hors du cluster | Service LoadBalancer, ou contrôleur d'Ingress |
| Plusieurs applications, une seule adresse | aiguiller par le nom demandé et le chemin |
| Les clients exigent HTTPS | un certificat, son autorité, son renouvellement |
| Plusieurs équipes partagent le point d'entrée | qui décide de quoi : la Gateway API |
| Essayer une nouvelle version sur 10 % des clients | une route pondérée |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Un Service LoadBalancer | une adresse de plus par application ; répond quel que soit le nom demandé |
| Un Ingress derrière Traefik | une adresse pour tous ; nom inconnu : 404 |
| Ce que voit l'application | `X-Forwarded-For` : l'adresse d'un nœud, pas celle du client |
| Certificat demandé par une annotation | prêt en 0 à 3 s, valable 90 jours, renouvelé à J-30 |
| Client sans l'autorité du labo, ou sans nom (SNI) | refusé ; certificat par défaut de Traefik |
| Route d'un espace de noms non autorisé | refusée : `NotAllowedByListeners` |
| Route pondérée 90/10, 200 requêtes | 180 et 20, exactement |

## Plan du chapitre

1. [Une adresse pour plusieurs applications](controleur/) : Service
   LoadBalancer, contrôleur et Ingress.
2. [HTTPS](https/) : cert-manager, l'autorité, le nom, la redirection.
3. [La Gateway API](gateway/) : classes, passerelles et routes, une par
   rôle.
