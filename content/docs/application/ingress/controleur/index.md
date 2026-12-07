---
title: "III.3.1 Une adresse pour plusieurs applications"
weight: 1
---

# III.3.1 Une adresse pour plusieurs applications

## Le Service LoadBalancer, et ses limites

Le chapitre II.5 a présenté les types de Service. Le plus simple pour sortir
du cluster est le **LoadBalancer** : le cluster demande une adresse à son
fournisseur (un répartiteur de charge du fournisseur de cloud, ou MetalLB dans
le labo), et la fait pointer vers le Service.
[`boutique-lb.yaml`](boutique-lb.yaml) :

```yaml
apiVersion: v1
kind: Service
metadata:
  name: boutique-directe
  namespace: boutique
spec:
  type: LoadBalancer              # MetalLB lui donne une adresse à elle
  selector:
    app: boutique
  ports:
    - port: 80
      targetPort: 8080
```

Cela marche, mais :

- **une adresse par application** : dix applications, dix adresses, et chez
  un fournisseur de cloud, dix répartiteurs facturés ;
- **des paquets, pas des requêtes** : le Service transmet des connexions TCP
  sans les lire. Il ne sait ni quel nom le client a demandé, ni quel chemin,
  et ne fait pas de HTTPS.

## Le contrôleur d'Ingress

Un **contrôleur d'Ingress** est un serveur mandataire (*reverse proxy*) qui
tourne dans le cluster, derrière **une seule** adresse. Il lit chaque requête
HTTP, et choisit le Service d'après des **règles** : les objets **Ingress**.
[`ingress.yaml`](ingress.yaml) met la boutique et la vitrine derrière
Traefik :

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: boutique
  namespace: boutique
spec:
  ingressClassName: traefik       # le contrôleur qui doit le servir
  rules:
    - host: boutique.lab.internal
      http:
        paths:
          - path: /qui              # un chemin vers la vitrine…
            pathType: Prefix
            backend:
              service:
                name: vitrine
                port:
                  number: 80
          - path: /                 # … et tout le reste vers la boutique
            pathType: Prefix
            backend:
              service:
                name: boutique
                port:
                  number: 80
    - host: vitrine.lab.internal
      # (même forme : tout vers la vitrine)
```

`ingressClassName` désigne le contrôleur : un cluster peut en avoir
plusieurs, et chacun ne sert que les Ingress de sa classe. La **vitrine**
([`vitrine.yaml`](vitrine.yaml)) est `whoami`, un petit serveur qui renvoie la
requête reçue : on voit ce que le contrôleur transmet.

![À gauche, une adresse par application, sans lecture des requêtes ; à droite, Traefik derrière une adresse, qui aiguille par nom et chemin](controleur.svg)

Reste le **nom** : `boutique.lab.internal` doit mener à l'adresse de Traefik.
C'est le travail du DNS, pas de l'Ingress. Dans le labo, **external-dns** lit
une annotation du Service de Traefik et publie les noms dans le DNS
`lab.internal` ; en production, le même outil remplit le DNS du fournisseur de
cloud.

## La démonstration

Le script [`demo.sh`](demo.sh) installe Traefik s'il manque, puis la boutique
et la vitrine dans le **labo complet**. Les requêtes partent **du poste**,
comme celles d'un client : le DNS du labo donne l'adresse, que `curl
--resolve` utilise. Sortie complète : [`resultats.txt`](resultats.txt).

**Un Service LoadBalancer** :

```text
boutique-directe : 192.168.56.202 (adresses MetalLB en service : 2, puis 3)
curl http://192.168.56.202/
  {"pod":"boutique-6774965c76-45rss","service":"boutique","version":"0.2.0"}
même adresse, Host: n-importe-quoi.example -> HTTP 200
```

La boutique répond, sur une adresse à elle, prise dans la réserve de MetalLB.
Et elle répond **quel que soit le nom** demandé : le Service ne lit pas la
requête.

**Traefik et un Ingress** :

```text
  INGRESS    CLASSE    ADRESSE
  boutique   traefik   192.168.56.201
DNS du labo : boutique.lab.internal -> 192.168.56.201
DNS du labo : vitrine.lab.internal -> 192.168.56.201
http://boutique.lab.internal/
  {"pod":"boutique-6774965c76-45rss","service":"boutique","version":"0.2.0"}
http://boutique.lab.internal/qui et http://vitrine.lab.internal/ :
  Hostname: vitrine-87cb85b6c-bx7d8 ; Hostname: vitrine-87cb85b6c-bx7d8
même adresse 192.168.56.201, Host: n-importe-quoi.example -> HTTP 404
```

Deux noms, une adresse : celle de Traefik. Le nom choisit l'application, le
chemin `/qui` aussi ; un nom inconnu reçoit un 404 de Traefik, qui ne sait à
qui le transmettre.

**Ce que reçoit l'application** :

```text
  Host: vitrine.lab.internal
  X-Forwarded-For: 192.168.56.12
  X-Forwarded-Host: vitrine.lab.internal
  X-Forwarded-Port: 80
  X-Forwarded-Proto: http
  X-Forwarded-Server: traefik-5c596d98d8-74wdx
  X-Real-Ip: 192.168.56.12
le poste qui a fait la requête : 192.168.56.1
```

Traefik ajoute des en-têtes `X-Forwarded-*` : l'application sait quel nom,
quel port et quel protocole le client a utilisés, ce qui lui sert à écrire ses
liens et ses redirections. Mais `X-Forwarded-For`, censé donner l'adresse du
client, donne **celle d'un nœud** (`.12`, `node02`) : en entrant par le
Service de Traefik, la connexion a été traduite par kube-proxy (chapitre
II.5.3), qui a remplacé l'adresse du poste par la sienne.

> [!NOTE]
> Pour garder l'adresse du client, le Service de Traefik peut passer en
> `externalTrafficPolicy: Local` : le trafic n'entre que par les nœuds où
> tourne Traefik, sans traduction. C'est un réglage d'exploitation, que le
> chapitre III.7 reprendra avec la limitation de débit, qui en a besoin.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Retirer `ingressClassName` de l'Ingress. Traefik le sert-il encore ?
   Pourquoi la valeur `isDefaultClass: false` de
   [`traefik-valeurs.yaml`](../traefik-valeurs.yaml) compte-t-elle ici ?
3. Demander `http://boutique.lab.internal/quinze`. Qui répond, et pourquoi ?
   Et avec `pathType: Exact` ?

La [page suivante](../https/) passe la boutique en HTTPS.
