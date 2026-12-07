---
title: "III.3.3 La Gateway API"
weight: 3
---

# III.3.3 La Gateway API

## Ce qui manque à l'Ingress

La page précédente l'a montré : tout ce qui dépasse « tel nom, tel chemin,
tel Service » passe par des **annotations**, propres à chaque contrôleur. Et
un Ingress mélange ce qui appartient à des équipes différentes : le nom et le
certificat, qui regardent l'équipe plateforme, avec les chemins et les
Services, qui regardent l'équipe de l'application. Le projet Kubernetes a
**gelé** l'Ingress : il reste pris en charge, mais n'évoluera plus. Son
successeur est la **Gateway API**, un ensemble de ressources installées à
part (v1.7.0 ici, par [`traefik.sh`](../traefik.sh)), que les contrôleurs
implémentent : Traefik, Istio, Envoy Gateway, Cilium…

Elle découpe l'exposition en trois objets, **un par rôle** :

| Objet | Qui l'écrit | Ce qu'il dit |
|---|---|---|
| **GatewayClass** | le fournisseur du contrôleur | « Traefik sait réaliser des passerelles » |
| **Gateway** | l'équipe plateforme | une passerelle : ses points d'entrée, ses certificats, les équipes admises |
| **HTTPRoute** | l'équipe de l'application | ses noms, ses chemins, ses Services, ses poids |

Chacun dans son espace de noms, avec ses droits RBAC : l'équipe boutique écrit
ses routes sans pouvoir toucher au certificat ni à la passerelle.

![GatewayClass du fournisseur, Gateway de l'équipe plateforme, HTTPRoute de l'équipe boutique ; une route d'un espace de noms non autorisé est refusée](gateway.svg)

La passerelle de l'équipe plateforme ([`passerelle.yaml`](passerelle.yaml)),
avec un certificat pour tous les noms du labo :

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: lab
  namespace: passerelles
spec:
  gatewayClassName: traefik       # le contrôleur qui la réalise
  listeners:
    - name: https
      protocol: HTTPS
      port: 8443                  # le port d'écoute de Traefik (websecure)
      hostname: "*.lab.internal"
      tls:
        certificateRefs:
          - name: lab-internal-tls
      allowedRoutes:
        namespaces:
          from: Selector          # pas toutes les équipes : celles marquées
          selector:
            matchLabels:
              passerelle: lab
    # (et un point d'entrée http, port 8000, même forme)
```

Les routes de l'équipe boutique ([`routes.yaml`](routes.yaml)) : la
redirection vers HTTPS, et la boutique, partagée avec une version canari
([`canari.yaml`](canari.yaml)) :

```yaml
kind: HTTPRoute
metadata:
  name: boutique
  namespace: boutique
spec:
  parentRefs:
    - name: lab
      namespace: passerelles
      sectionName: https
  hostnames: ["boutique.lab.internal"]
  rules:
    - backendRefs:
        - name: boutique
          port: 80
          weight: 90              # 90 % du trafic à la version en place…
        - name: boutique-canari
          port: 80
          weight: 10              # … et 10 % à la nouvelle
```

La redirection, qui demandait un middleware et une annotation avec l'Ingress,
est ici un **filtre de la norme**, que tout contrôleur comprend :

```yaml
  rules:
    - filters:
        - type: RequestRedirect   # dans la norme : pas d'annotation
          requestRedirect:
            scheme: https
            statusCode: 301
```

## La démonstration

Le script [`demo.sh`](demo.sh) joue les deux équipes dans le **labo
complet**, puis une troisième, qui n'a pas été invitée
([`intrus.yaml`](intrus.yaml)). Sortie complète :
[`resultats.txt`](resultats.txt).

**Les classes de passerelle** :

```text
  CLASSE         CONTROLEUR
  istio          istio.io/gateway-controller
  istio-remote   istio.io/unmanaged-gateway
  traefik        traefik.io/gateway-controller
```

Traefik a déclaré sa classe à son installation. Istio, déjà présent dans le
labo, a déclaré les siennes de lui-même, dès l'arrivée des ressources de la
Gateway API : deux contrôleurs cohabitent, et chaque passerelle choisit le
sien par sa classe.

**La passerelle de l'équipe plateforme** :

```text
  PASSERELLE   CLASSE    ADRESSE          PROGRAMMEE
  lab          traefik   192.168.56.201   True
  certificat : ["*.lab.internal"], prêt : True
```

`Programmed` : Traefik a pris en charge la passerelle, sur son adresse. Le
certificat, demandé par un objet `Certificate` explicite, couvre tous les
noms du labo.

**Les routes de l'équipe boutique** :

```text
  route vers-https : True (Accepted) ; route boutique : True (Accepted)
https://boutique.lab.internal/ :
  {"pod":"boutique-6774965c76-gt667","service":"boutique","version":"0.2.0"}
http://boutique.lab.internal/ -> HTTP 301 vers https://boutique.lab.internal/
```

Une route dit dans son **statut** si la passerelle l'a acceptée : c'est le
premier endroit où regarder quand un nom ne répond pas.

**Une route d'un espace de noms non autorisé** :

```text
  route intrus/detournement : False (NotAllowedByListeners)
```

L'espace de noms `intrus` n'a pas le label `passerelle=lab` : sa route, qui
voulait capter `boutique.lab.internal`, est refusée, et le dit. Avec des
Ingress, rien n'empêche deux équipes de déclarer le même nom ; le résultat
dépend du contrôleur.

**Un canari** :

```text
200 requêtes sur https://boutique.lab.internal/, réparties par pod :
  boutique         180 requêtes (90 %)
  boutique-canari   20 requêtes (10 %)
```

Exactement 180 et 20 : Traefik répartit les poids par un tourniquet pondéré,
pas au hasard. On essaie la nouvelle version sur une part des clients, on
regarde ses erreurs, puis on monte son poids, jusqu'à 100. Le chapitre IV.5
reviendra sur le canari, avec Istio et ses routes plus fines.

> [!TIP]
> Ingress ou Gateway API ? Pour un nouveau projet, la Gateway API : elle est
> stable, portable d'un contrôleur à l'autre, et c'est là que se font les
> nouveautés. Les Ingress existants continuent de fonctionner ; on les
> migre quand on change de contrôleur, ce qui était le cas de beaucoup
> d'équipes après le retrait d'ingress-nginx.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter le label `passerelle=lab` à l'espace de noms `intrus`. Que devient
   le statut de sa route, et qui répond à `boutique.lab.internal` ?
3. Ajouter à la route `boutique` une règle qui envoie au canari les requêtes
   portant l'en-tête `X-Canari: oui` (`matches.headers`). Vérifier avec
   `curl -H 'X-Canari: oui'`.

## Ce qu'il faut retenir du chapitre

- **Un Service LoadBalancer expose une application, un contrôleur les expose
  toutes.** Une adresse, des règles par nom et par chemin, et le HTTPS au même
  endroit.
- **Le nom est l'affaire du DNS.** L'Ingress ou la route disent quoi faire
  d'un nom ; external-dns, ou quelqu'un, doit le faire pointer vers le
  contrôleur.
- **L'application ne voit pas le client.** Elle reçoit des en-têtes
  `X-Forwarded-*`, et une adresse source qui peut être celle d'un nœud.
- **Un certificat se gère seul.** cert-manager le demande, le range et le
  renouvelle ; reste à ce que les clients connaissent son autorité, donnent le
  bon nom, et aient la bonne heure.
- **L'Ingress est gelé, la Gateway API lui succède.** Un objet par rôle, la
  redirection et les poids dans la norme, et des routes qui disent si elles
  sont acceptées.
