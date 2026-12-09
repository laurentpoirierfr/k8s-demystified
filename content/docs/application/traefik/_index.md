---
title: "III.7 Traefik en détail"
bookCollapseSection: true
weight: 7
---

# Chapitre III.7 — Traefik en détail

Le chapitre III.3 a installé Traefik pour exposer la boutique, en s'en
tenant aux objets communs à tous les contrôleurs : l'Ingress et la Gateway
API. Celui-ci ouvre la boîte à outils de Traefik lui-même : ses routes, ses
middlewares, son tableau de bord, la question de l'adresse du client, et le
**TLS mutuel**, qui identifie les machines qui appellent la boutique.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), avec le Traefik du
[chapitre III.3](../ingress/) (v3.8), la boutique et la vitrine.

## Le fil rouge : la boutique ouverte aux magasins

| Situation | Ce qu'il faut savoir |
|---|---|
| Des en-têtes de sécurité sur toutes les réponses | IngressRoute, middleware `headers` |
| Les métriques ne doivent pas être publiques | middleware `basicAuth` |
| Un client appelle `/calcul` en boucle | middleware `rateLimit`, 429 |
| Voir ce que Traefik a compris | son API et son tableau de bord, par `port-forward` |
| Une route réservée au poste de l'exploitant | `ipAllowList`, et l'adresse du client |
| Les caisses des magasins appellent la boutique | le TLS mutuel : TLSOption, certificats clients |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| `/metrics`, sans puis avec mot de passe | 401, puis 200 |
| 20 requêtes d'un coup sur `/calcul` (5 d'avance, 2 par seconde) | 5 × 200, 15 × 429 ; pareil après 3 s de pause |
| Ordre des routes | par longueur de règle : 55, 54, puis 29 |
| `externalTrafficPolicy: Cluster` | Traefik voit `192.168.56.12` (un nœud) ; liste blanche : 403 |
| `externalTrafficPolicy: Local` | Traefik voit `192.168.56.1` (le poste) ; 200 |
| mTLS, client sans certificat | `certificate required` |
| mTLS, même nom, autre autorité | `unknown ca` |
| mTLS, la caisse de Lyon | 200 ; la vitrine reçoit `CN=caisse-lyon` |

## Plan du chapitre

1. [Routes et middlewares](routes/) : IngressRoute, en-têtes, mot de passe,
   frein, et l'API de Traefik.
2. [L'adresse du client](client/) : `externalTrafficPolicy`, liste blanche,
   et `X-Forwarded-For`.
3. [Le TLS mutuel](mtls/) : un certificat pour chaque caisse, et ce qui le
   distingue du mTLS d'Istio.
