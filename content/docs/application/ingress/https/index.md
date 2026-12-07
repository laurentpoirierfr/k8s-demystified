---
title: "III.3.2 HTTPS"
weight: 2
---

# III.3.2 HTTPS

## Ce qu'il faut pour HTTPS

Pour parler HTTPS, Traefik doit présenter au client un **certificat** : un
document qui associe un nom (`boutique.lab.internal`) à une clé, signé par une
**autorité** en qui le client a confiance. Trois questions, donc :

- **qui signe ?** Sur Internet, une autorité publique, souvent Let's Encrypt.
  Dans le labo, l'**autorité du labo**, que cert-manager connaît sous le nom
  `lab-ca-issuer` ;
- **qui demande, range et renouvelle ?** **cert-manager**, installé dans le
  cluster. Il range le certificat et sa clé dans un Secret de type
  `kubernetes.io/tls`, et le renouvelle avant son échéance ;
- **qui le présente ?** Traefik, qui lit le Secret cité par l'Ingress.

Il suffit d'une annotation et d'un bloc `tls` dans l'Ingress
([`https.yaml`](https.yaml)) :

```yaml
metadata:
  annotations:
    # cert-manager lit l'annotation et demande le certificat à l'autorité
    cert-manager.io/cluster-issuer: lab-ca-issuer
spec:
  ingressClassName: traefik
  tls:
    - hosts:
        - boutique.lab.internal
      secretName: boutique-tls    # où cert-manager range clé et certificat
```

![cert-manager fait signer le certificat par l'autorité du labo et le range dans un Secret, que Traefik présente ; le client l'accepte s'il connaît l'autorité et donne le nom](https.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique dans le **labo complet**,
lui ajoute HTTPS, puis l'interroge du poste. Il lit l'autorité du labo dans le
cluster (Secret `lab-ca-secret`), pour vérifier le certificat comme le ferait
un poste qui l'a installée. Sortie complète : [`resultats.txt`](resultats.txt).

**Le certificat** :

```text
Certificate boutique-tls créé par cert-manager, prêt en 3 s
  noms : ["boutique.lab.internal"]
  autorité : ClusterIssuer/lab-ca-issuer
  valable jusqu au : 2027-03-07T13:42:00Z
  renouvelé à partir du : 2027-02-05T13:42:00Z
Secret boutique-tls : kubernetes.io/tls, clés ca.crt tls.crt tls.key
```

cert-manager a vu l'annotation, créé un objet **Certificate**, obtenu la
signature, et rangé le résultat dans le Secret, en 3 s (de 0 à 3 s sur cinq
passages). Le certificat
vaut **90 jours** ; cert-manager le renouvellera de lui-même **30 jours**
avant, sans que personne n'y pense. C'est tout l'intérêt : un certificat
expiré est l'une des pannes les plus banales, et les plus évitables.

**HTTPS vu du poste** :

```text
curl https://boutique.lab.internal/ avec l'autorité du labo :
  {"pod":"boutique-6774965c76-w4wlp","service":"boutique","version":"0.2.0"}
  certificat présenté : DNS:boutique.lab.internal issuer=CN=k8s-lab-ca
le même, avec les seules autorités publiques :
  curl échoue (code 60) : unable to get local issuer certificate
la même adresse, sans dire le nom (pas de SNI) :
  certificat présenté : subject=CN=TRAEFIK DEFAULT CERT
```

Trois clients, trois réponses :

- avec l'autorité du labo, le certificat est accepté : son nom est le bon, et
  sa signature remonte à une autorité connue ;
- un client qui ne connaît que les **autorités publiques** le refuse : il ne
  sait pas qui est `k8s-lab-ca`. C'est ce que verrait un collègue dont le
  poste n'a pas fait l'étape `update-ca-certificates` de l'annexe C.2 ; sur
  Internet, c'est pourquoi on fait signer par une autorité publique ;
- un client qui ne **dit pas le nom** reçoit un certificat par défaut, refusé
  par tous. Une seule adresse sert plusieurs noms : c'est le client qui
  annonce, dès l'ouverture de la connexion chiffrée, le nom qu'il veut (SNI),
  et Traefik choisit le certificat d'après lui.

**HTTP redirigé vers HTTPS** :

```text
avant : http://boutique.lab.internal/ -> 200
après : http://boutique.lab.internal/ -> 301 vers https://boutique.lab.internal/
        https://boutique.lab.internal/ -> 200
```

Par défaut, la boutique répond aussi en clair. L'objet Ingress n'a **aucun
champ** pour rediriger vers HTTPS : chaque contrôleur l'offre à sa manière,
par des annotations. Chez Traefik, une annotation cite un **middleware**,
objet propre à Traefik ([`redirection.yaml`](redirection.yaml)) :

```yaml
apiVersion: traefik.io/v1alpha1
kind: Middleware
metadata:
  name: vers-https
  namespace: boutique
spec:
  redirectScheme:
    scheme: https
    permanent: true
# et, dans l'Ingress :
#   traefik.ingress.kubernetes.io/router.middlewares: >-
#     boutique-vers-https@kubernetescrd
```

> [!WARNING]
> Ces annotations ne valent que pour un contrôleur : celles d'ingress-nginx
> ne veulent rien dire pour Traefik, et inversement. Changer de contrôleur,
> comme beaucoup d'équipes ont dû le faire au retrait d'ingress-nginx, oblige
> à réécrire chaque Ingress qui en dépend. L'objet Ingress n'évoluera plus :
> sa succession, c'est la [Gateway API](../gateway/), où la redirection fait
> partie de la norme.

## L'heure compte

En écrivant ce chapitre, la première requête HTTPS a échoué, **avec**
l'autorité du labo : « certificate is not yet valid ». Les machines du labo
avançaient d'une dizaine de secondes sur le poste, leur synchronisation
d'horloge étant inactive. cert-manager date le début de validité au moment
exact de la signature : pour le poste, ce moment était encore dans le futur.
Le script attend désormais que l'horloge du poste l'ait passé. En production,
la même cause (une horloge qui dérive, faute de NTP) produit les mêmes refus,
souvent plus difficiles à expliquer.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Supprimer le Secret `boutique-tls`. Que fait cert-manager, et en combien
   de temps ?
3. Ajouter `vitrine.lab.internal` à `tls.hosts`. Combien de noms porte alors
   le certificat (`kubectl get certificate -o yaml`) ?
