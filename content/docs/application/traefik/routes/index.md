---
title: "III.7.1 Routes et middlewares"
weight: 1
---

# III.7.1 Routes et middlewares

## L'IngressRoute : le langage de Traefik

Le chapitre III.3 a décrit les routes de la boutique de deux façons
communes à tous les contrôleurs : l'**Ingress**, et la **Gateway API**. Ce
qui sortait du cadre (la redirection vers HTTPS) passait par une annotation.
Traefik a aussi son propre objet, l'**IngressRoute**, qui dit tout ce qu'il
sait faire sans annotation ([`route.yaml`](route.yaml)) :

```yaml
apiVersion: traefik.io/v1alpha1
kind: IngressRoute
metadata:
  name: boutique
  namespace: boutique
spec:
  entryPoints: [web]              # le port 80 de Traefik
  routes:
    - match: Host(`boutique.lab.internal`) && PathPrefix(`/metrics`)
      middlewares:                # appliqués dans l'ordre
        - name: entetes
        - name: garde
      services:
        - name: boutique
          port: 80
    - match: Host(`boutique.lab.internal`) && PathPrefix(`/calcul`)
      # (même forme : entetes, puis frein)
    - match: Host(`boutique.lab.internal`)
      # (même forme : entetes seul)
```

Une route a une **règle** (`match`), qui combine le nom, le chemin, une
méthode, un en-tête ; des **middlewares**, appliqués dans l'ordre ; et un ou
plusieurs **services**. Le prix de cette richesse : l'IngressRoute ne parle
qu'à Traefik. Changer de contrôleur, c'est la réécrire.

## Les middlewares

Un **middleware** traite la requête avant le service, ou la réponse après :
il ajoute un en-tête, demande un mot de passe, freine un client, réécrit un
chemin. C'est un objet à part ([`middlewares.yaml`](middlewares.yaml)), que
plusieurs routes peuvent partager :

```yaml
spec:
  headers:
    frameDeny: true               # X-Frame-Options: DENY
    contentTypeNosniff: true      # X-Content-Type-Options: nosniff
---
spec:
  basicAuth:
    secret: exploitation          # nom et mot de passe, dans un Secret
---
spec:
  rateLimit:
    average: 2                    # 2 requêtes par seconde en moyenne…
    period: 1s
    burst: 5                      # … et 5 d'avance au plus
```

![Une requête entre par le point d'entrée web, prend le premier routeur dont la règle correspond, traverse ses middlewares, puis atteint le Service boutique ; un middleware peut répondre à sa place](routes.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique dans le **labo
complet**, derrière l'IngressRoute et ses trois middlewares, et l'interroge
du poste. Sortie complète : [`resultats.txt`](resultats.txt).

**Les en-têtes de sécurité** :

```text
== 1. Les en-têtes de sécurité, sur toutes les routes
curl -I http://boutique.lab.internal/ :
  HTTP/1.1 200 OK
  X-Content-Type-Options: nosniff
  X-Frame-Options: DENY
  X-Servi-Par: traefik
```

Le middleware `entetes` ajoute à chaque réponse des en-têtes que les
navigateurs respectent : ne pas afficher la page dans un cadre d'un autre
site (`X-Frame-Options`), ne pas deviner le type d'un fichier
(`X-Content-Type-Options`). La boutique n'a rien à changer : c'est le
contrôleur qui les pose, pour toutes les applications qui le demandent.

**Un mot de passe sur `/metrics`** :

```text
== 2. Un mot de passe sur /metrics
sans mot de passe : 401
mauvais mot de passe : 401
avec le bon :
  boutique_commandes_total 0
  boutique_requete_duree_secondes_bucket{route="GET /{$}",le="0.005"} 1
et la page d'accueil, toujours ouverte : 200
```

Les métriques de la boutique (chapitre IV.3) n'ont pas à être publiques. Le
middleware `garde` demande un nom et un mot de passe (authentification HTTP
*basic*), lus dans un Secret de type `kubernetes.io/basic-auth` ; le reste de
la boutique reste ouvert. Le mot de passe circule en clair sur HTTP : en
vrai, cette route passerait en HTTPS (page III.3.2).

**Un frein sur `/calcul`** :

```text
== 3. Un frein sur /calcul : 2 par seconde, 5 d'avance
vague 1, 20 requêtes d'un coup : 5 × 200, 15 × 429
  (3 s de pause)
vague 2, 20 requêtes d'un coup : 5 × 200, 15 × 429
la page d'accueil, pendant ce temps : 200
un refus vu du client :
  HTTP/1.1 429 Too Many Requests
  Retry-After: 1
```

`/calcul` est la route coûteuse de la boutique (chapitre III.5). Le
middleware `frein` est un **seau à jetons** : le client dispose de 5 jetons
d'avance (`burst`), et en regagne 2 par seconde (`average`). Vingt requêtes
d'un coup : 5 passent, 15 reçoivent **429** (*Too Many Requests*), avec
`Retry-After: 1` pour dire quand revenir. Après 3 s de pause, le seau est de
nouveau plein, mais pas au-delà de ses 5 jetons. La page d'accueil, sur une
autre route, n'est pas freinée.

> [!WARNING]
> Le frein compte par **adresse de client**. Or, dans le labo, Traefik voit
> l'adresse d'un nœud, pas celle du client (page III.3.1) : tous les clients
> qui passent par ce nœud partagent le même seau. La [page
> suivante](../client/) règle ce problème.

## Ce que Traefik a compris

Traefik a une API, et un tableau de bord qui la montre. Ils ne sont pas
exposés par défaut, et c'est voulu : ils disent tout de la configuration.
[`tableau-de-bord.yaml`](tableau-de-bord.yaml) les sert sur le port interne
8080 de Traefik, que son Service n'expose pas : on y accède par `kubectl
port-forward`, avec les droits de `kubectl`.

```text
== 4. Ce que Traefik a compris : son API
les routeurs de l'espace de noms boutique, dans l'ordre où Traefik les essaie :
  Host(…) && PathPrefix(`/metrics`)
    priorité 55 ; middlewares : entetes, garde
  Host(…) && PathPrefix(`/calcul`)
    priorité 54 ; middlewares : entetes, frein
  Host(…)
    priorité 29 ; middlewares : entetes
```

Traefik essaie les routeurs dans l'ordre de leur **priorité**, qui vaut par
défaut la longueur de la règle : la plus précise passe d'abord. `/metrics`
(55 caractères) et `/calcul` (54) passent avant la règle générale (29), qui
attrape tout le reste. Le champ `priority` d'une route l'impose quand cet
ordre ne convient pas. Le tableau de bord montre la même chose, dans un
navigateur, à `http://localhost:18080/dashboard/` pendant le
`port-forward`.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Mettre `frein` **avant** `entetes` sur la route `/calcul`. Une réponse 429
   porte-t-elle encore `X-Frame-Options` ? Pourquoi ?
3. Ajouter à la route générale un middleware `stripPrefix` qui retire `/v1`,
   et appeler `/v1/produits`. Que reçoit la boutique ?
