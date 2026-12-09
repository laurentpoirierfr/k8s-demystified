---
title: "III.7.3 Le TLS mutuel (mTLS)"
weight: 3
---

# III.7.3 Le TLS mutuel (mTLS)

## Le serveur prouve qui il est. Et le client ?

En HTTPS ordinaire (page III.3.2), seul le **serveur** présente un
certificat : le client vérifie qu'il parle bien à `vitrine.lab.internal`. Le
serveur, lui, ne sait rien du client ; il lui demandera un mot de passe ou un
jeton, plus tard, dans la requête.

Dans le **TLS mutuel** (*mTLS*), le client présente aussi un certificat,
pendant la poignée de main TLS, avant toute requête. Le serveur le vérifie
avec une autorité qu'il a choisie. Sans certificat valable, pas de
connexion : rien n'atteint l'application. C'est la façon courante
d'identifier des **machines** : les caisses des magasins qui appellent la
boutique, un partenaire qui appelle une API, un service qui en appelle un
autre.

## Les pièces

cert-manager émet les deux certificats, avec l'autorité du labo
([`certificats.yaml`](certificats.yaml)) ; celui du client a l'usage `client
auth` :

```yaml
spec:
  secretName: caisse-lyon         # sa clé ne doit jamais quitter la caisse
  commonName: caisse-lyon         # l'identité du client
  subject:
    organizations: [Boutique]
    organizationalUnits: [magasins]
  duration: 720h                  # 30 jours
  usages: [client auth]           # un certificat de client, pas de serveur
```

Traefik exige le certificat client par une **TLSOption**, que la route
désigne ; un middleware `passTLSClientCert` transmet ensuite l'identité du
client à l'application ([`mtls.yaml`](mtls.yaml)) :

```yaml
kind: TLSOption
spec:
  minVersion: VersionTLS12
  clientAuth:
    secretNames: [autorite-clients]   # les autorités acceptées (ca.crt)
    clientAuthType: RequireAndVerifyClientCert
---
kind: IngressRoute
spec:
  entryPoints: [websecure]        # le port 443
  # routes : vitrine.lab.internal, middleware identite
  tls:
    secretName: vitrine-tls       # le certificat du serveur
    options:
      name: client-exige          # et l'exigence envers le client
```

Le Secret `autorite-clients` ne contient que le certificat **public** de
l'autorité (`ca.crt`) : de quoi vérifier une signature, pas de quoi signer.

![La caisse et Traefik échangent leurs certificats, tous deux signés par l'autorité du labo ; Traefik refuse un client sans certificat ou d'une autre autorité, et transmet l'identité du bon à la vitrine](mtls.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la vitrine dans le **labo complet**,
fait émettre les certificats, et appelle la vitrine du poste avec trois
clients. Sortie complète : [`resultats.txt`](resultats.txt).

```text
== 1. Les certificats, émis par cert-manager
  le serveur, vitrine-tls :
    DNS:vitrine.lab.internal
    issuer=CN=k8s-lab-ca
    notAfter=Mar  9 17:42:17 2027 GMT
  le client, caisse-lyon :
    subject=O=Boutique, OU=magasins, CN=caisse-lyon
    issuer=CN=k8s-lab-ca
    notAfter=Jan  8 17:42:18 2027 GMT
    usage : TLS Web Client Authentication
```

Le certificat du serveur porte un nom DNS, celui du client une identité
(`CN=caisse-lyon`, l'organisation et l'unité), et l'usage `TLS Web Client
Authentication` : il ne pourrait pas servir à un serveur. Il vaut 30 jours
(`duration: 720h`) : cert-manager le renouvellera, et la caisse devra
recevoir le nouveau. C'est le vrai travail du mTLS : **distribuer** et
**renouveler** les certificats des clients.

```text
== 2. Un client sans certificat
  curl échoue (code 56) : tlsv13 alert certificate required
```

Sans certificat, Traefik coupe la poignée de main : `certificate required`.
L'application n'a rien vu passer.

```text
== 3. Un client avec le certificat d'une autre autorité
  même nom (CN=caisse-lyon), mais signé par lui-même :
  curl échoue (code 56) : tlsv1 alert unknown ca
```

Un certificat au **même nom**, mais signé par une autre autorité (ici, par
lui-même) : refusé, `unknown ca`. Le nom ne prouve rien ; seule la signature
d'une autorité de confiance compte.

```text
== 4. La caisse de Lyon, avec son certificat
  code : 200
  la vitrine reçoit, de Traefik :
    Subject=O=Boutique,OU=magasins,CN=caisse-lyon ; échéance 2027-01-08
    Subject=CN=k8s-lab-ca ; échéance 2036-12-02
```

La caisse de Lyon passe. Traefik transmet à la vitrine ce qu'il a vérifié,
dans l'en-tête `X-Forwarded-Tls-Client-Cert-Info` : le sujet et l'échéance
de chaque certificat de la chaîne présentée par le client (le sien, puis
l'autorité). L'application peut s'en servir pour **autoriser** : la caisse
de Lyon voit les stocks de Lyon, pas ceux de Bordeaux.

> [!WARNING]
> L'application ne doit croire cet en-tête que s'il vient de Traefik : un
> client qui contourne Traefik (en appelant le Service de l'intérieur du
> cluster) peut l'écrire lui-même. Une NetworkPolicy (chapitre IV.4) réserve
> l'accès à la vitrine aux seuls pods de Traefik.

## Le mTLS d'Istio, et celui-ci

Le chapitre IV.5 rencontrera un autre mTLS, celui d'**Istio** : chaque pod y
reçoit automatiquement un certificat, et tous les appels **entre services**
du cluster sont chiffrés et authentifiés, sans que personne ne distribue
quoi que ce soit. Les deux se complètent :

| | mTLS de Traefik | mTLS d'Istio |
|---|---|---|
| Entre qui | un client **extérieur** et le point d'entrée | les pods **du cluster** entre eux |
| Certificats des clients | émis, distribués et renouvelés par l'équipe | émis et renouvelés automatiquement, pour chaque pod |
| L'identité | le sujet du certificat (`CN=caisse-lyon`) | le compte de service du pod |
| L'application | lit l'identité dans un en-tête | n'en sait rien, sauf si on la lui transmet |

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Remplacer `RequireAndVerifyClientCert` par `VerifyClientCertIfGiven`.
   Que devient le client sans certificat ? Et celui de l'autre autorité ?
3. Émettre un second certificat, `caisse-bordeaux`, avec une durée de 1 h.
   Quand cert-manager le renouvelle-t-il (`kubectl get certificate -o
   yaml`, champ `renewalTime`) ?

## Ce qu'il faut retenir du chapitre

- **L'IngressRoute dit tout ce que Traefik sait faire**, sans annotation ;
  elle ne parle qu'à Traefik (III.7.1).
- **Un middleware traite la requête avant le service** : en-têtes de
  sécurité, mot de passe (401), frein (429, avec `Retry-After`). Il peut
  répondre à la place de l'application.
- **Le frein est un seau à jetons** : 5 requêtes d'avance, puis 2 par
  seconde ; 20 requêtes d'un coup, 5 passent.
- **Traefik essaie les routes de la plus précise à la plus générale**, par
  la longueur de leur règle ; son API le montre, par `port-forward`.
- **Traefik ne voit l'adresse du client qu'en `externalTrafficPolicy:
  Local`** : en `Cluster`, il voit un nœud, et une liste blanche refuse le
  poste qu'elle devait laisser passer (III.7.2).
- **Le mTLS identifie le client avant toute requête** : sans certificat,
  `certificate required` ; d'une autre autorité, `unknown ca` ; avec le bon,
  son identité passe à l'application (III.7.3).

La partie IV passe à l'exploitation au quotidien, en commençant par les
commandes `kubectl` indispensables.
