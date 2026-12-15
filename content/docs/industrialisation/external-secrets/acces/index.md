---
title: "V.5.3 Qui lit quoi, et quel outil"
weight: 3
---

# V.5.3 Qui lit quoi, et quel outil

## La frontière, c'est Vault

Un SecretStore est un objet de l'espace de noms : n'importe quelle équipe
peut en écrire un, et y citer le rôle de Vault de son choix. La protection
n'est donc pas dans le cluster, mais dans **Vault** : le rôle `boutique`
n'accepte que le compte `boutique-secrets` de l'espace de noms `boutique`,
et sa politique ne donne que la lecture de `secret/boutique/*`.

## La démonstration

Le script [`demo.sh`](demo.sh) fait demander le secret de la boutique par
une autre équipe, puis le fait lire par deux opérateurs, ESO et **Vault
Secrets Operator** (VSO), déjà installé dans le labo complet
([`vso.yaml`](vso.yaml)). Sortie complète : [`resultats.txt`](resultats.txt).

**L'espace de noms catalogue demande le secret de la boutique** :

```text
== 1. L'espace de noms catalogue demande le secret de la boutique
  SecretStore catalogue/vault : InvalidProviderConfig
  unable to create client
  et Vault, directement : ['namespace not authorized']
```

L'équipe catalogue a copié le SecretStore de la boutique, jusqu'au nom du
compte de service ([`intrus.yaml`](intrus.yaml)). Vault refuse :
`namespace not authorized`, le jeton vient du mauvais espace de noms. ESO
ne le dit qu'à demi-mot (`unable to create client`) : le vrai motif se lit
dans Vault, ou dans ses journaux d'audit.

**Le même secret, par ESO et par Vault Secrets Operator** :

```text
== 2. Le même secret, par ESO et par Vault Secrets Operator
  Secret postgres      créé par ExternalSecret     empreinte 6f3fb887d089
  Secret postgres-vso  créé par VaultStaticSecret  empreinte 6f3fb887d089
```

**Le mot de passe change dans Vault** :

```text
== 3. Le mot de passe change dans Vault
  secret/boutique/postgres, version 2
  ESO : 14 s ; Vault Secrets Operator : 12 s (relecture toutes les 15 s)
  empreintes : postgres e58a8bcec0f4, postgres-vso e58a8bcec0f4
```

Deux opérateurs, deux Secrets, la même valeur, et la même réactivité : pour
recopier un secret statique, ils se valent. Leurs différences sont
ailleurs.

## External Secrets ou Vault : quel outil pour quel cas

Quatre façons d'amener un secret de Vault jusqu'à un pod :

| Outil | Ce qu'il fait | Le pod reçoit |
|---|---|---|
| **External Secrets Operator** | recopie des secrets de **n'importe quel coffre** (Vault, AWS, GCP, Azure, 1Password…) en Secrets | un Secret Kubernetes |
| **Vault Secrets Operator** | recopie des secrets de **Vault seul**, dont ses secrets dynamiques et ses certificats | un Secret Kubernetes |
| **Injecteur de Vault** (Vault Agent) | ajoute au pod un conteneur qui lit Vault et écrit les secrets en fichiers | des fichiers, sans Secret |
| **Pilote CSI** (Secrets Store CSI) | monte les secrets comme un volume, au démarrage du pod | un volume, sans Secret |

Les cas d'usage :

- **Plusieurs coffres, ou un fournisseur de cloud** : ESO. Le même
  ExternalSecret lit AWS Secrets Manager en production et Vault en
  recette ; changer de coffre ne change que le SecretStore. Il sait aussi
  **générer** des secrets (mots de passe, jetons de registre) et en
  **écrire** dans le coffre (`PushSecret`). C'est le choix neutre, celui
  d'une plateforme qui ne veut dépendre d'aucun coffre.
- **Tout est dans Vault, et l'on veut tout Vault** : VSO. Les **secrets
  dynamiques** (`VaultDynamicSecret` : un utilisateur PostgreSQL à durée de
  vie limitée, page V.5.2), les certificats de sa PKI (`VaultPKISecret`),
  et le **redémarrage automatique** des Deployments quand un secret change
  (`rolloutRestartTargets`), qu'ESO laisse à un outil tiers.
- **Aucun secret dans etcd** : l'injecteur de Vault, ou le pilote CSI. Le
  secret ne devient jamais un objet Kubernetes : qui lit les Secrets de
  l'espace de noms ne le voit pas. En échange, chaque pod parle à Vault (ou
  porte un conteneur de plus), et l'application lit un fichier.
- **Ni coffre ni opérateur** : chiffrer le secret **dans git**, avec Sealed
  Secrets ou SOPS. Le dépôt reste la seule source, Argo CD déchiffre ou un
  contrôleur le fait ; mais la rotation et la révocation redeviennent
  manuelles.

Dans tous les cas, git ne contient plus que des **références** (ou du
chiffré) : c'est ce qui rend le GitOps du chapitre V.3 possible jusqu'aux
mots de passe.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter `catalogue` aux `bound_service_account_namespaces` du rôle
   `boutique` dans Vault, et relancer l'étape 1. Que lit maintenant
   l'équipe catalogue, et pourquoi est-ce une mauvaise idée ?
3. Ajouter à [`vso.yaml`](vso.yaml) `rolloutRestartTargets` vers le
   Deployment de la boutique, et changer le mot de passe dans Vault. Que
   fait VSO ?

## Ce qu'il faut retenir du chapitre

- **Un secret n'a rien à faire dans git**, pas même encodé en base64 : le
  mot de passe de PostgreSQL y figurait dans 14 fichiers (V.5.1).
- **ESO recopie le secret d'un coffre en Secret Kubernetes** ; git ne garde
  que le SecretStore (où, et avec quelle identité) et l'ExternalSecret
  (quoi, et sous quel nom).
- **L'identité, c'est le compte de service** : Vault vérifie son jeton
  auprès du serveur d'API ; un autre espace de noms est refusé
  (`namespace not authorized`) (V.5.3).
- **Une rotation a deux bouts** : le Secret suit en une dizaine de
  secondes, mais les pods gardent l'ancienne valeur jusqu'au redémarrage,
  et la base doit changer elle aussi (V.5.2).
- **ESO pour la neutralité** entre coffres ; **VSO** pour tout Vault (secrets
  dynamiques, PKI, redémarrage) ; **injecteur ou CSI** pour qu'aucun secret
  ne passe par etcd.

Le chapitre V.4 se demande où faire tourner tout cela : un cloud managé, ou
son propre cluster.
