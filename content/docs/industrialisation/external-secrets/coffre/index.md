---
title: "V.5.1 Le secret hors de git"
weight: 1
---

# V.5.1 Le secret hors de git

## Un mot de passe dans quatorze fichiers

Depuis le chapitre III.1, le mot de passe de PostgreSQL est écrit dans les
manifestes de la boutique, suivi d'un commentaire : « à sortir de git :
chapitre V.5 ». Un Secret Kubernetes n'est qu'encodé en base64, pas
chiffré (chapitre III.1.2) ; dans git, il est lisible par quiconque lit le
dépôt, et il y reste, dans l'historique, même une fois retiré. En GitOps
(chapitre V.3), où git décrit tout, la question devient pressante : comment
décrire un Secret sans écrire le secret ?

La réponse : garder le secret dans un **coffre** (Vault, ou le gestionnaire
de secrets d'un fournisseur de cloud), et ne versionner qu'une
**référence**. **External Secrets Operator** (ESO), installé dans le labo
par [`eso.sh`](../eso.sh), lit le coffre et recopie le secret en Secret
Kubernetes ; les pods le lisent comme avant.

![Le mot de passe vit dans Vault ; le SecretStore et l'ExternalSecret, seuls dans git, disent à ESO où le lire et sous quel nom l'écrire ; ESO écrit le Secret que lisent les pods](coffre.svg)

Deux objets suffisent. Le **SecretStore** dit où est le coffre, et avec
quelle identité s'y présenter ([`secretstore.yaml`](../secretstore.yaml)) :

```yaml
kind: SecretStore
spec:
  provider:
    vault:
      server: https://192.168.56.20:8200   # Vault, sur la VM storage
      path: secret                         # le moteur KV…
      version: v2                          # … dans sa version 2
      auth:
        kubernetes:
          mountPath: kubernetes
          role: boutique                   # le rôle Vault de la boutique
          serviceAccountRef:
            name: boutique-secrets
```

L'**ExternalSecret** dit quel secret recopier, et sous quel nom
([`externalsecret.yaml`](../externalsecret.yaml)) :

```yaml
kind: ExternalSecret
spec:
  refreshInterval: 15s            # relire Vault toutes les 15 s (1h par défaut)
  secretStoreRef:
    name: vault
  target:
    name: postgres                # le Secret créé, et tenu à jour, par ESO
  data:
    - secretKey: password         # la clé dans le Secret
      remoteRef:
        key: boutique/postgres    # secret/data/boutique/postgres, dans Vault
        property: password
```

Pas de mot de passe pour entrer dans Vault : ESO présente un **jeton du
compte de service** `boutique-secrets`, que Vault fait vérifier par le
serveur d'API de Kubernetes. Le rôle `boutique` de Vault n'accepte que ce
compte, de cet espace de noms, et ne lui donne que la lecture de
`secret/boutique/*`.

## La démonstration

Le script [`demo.sh`](demo.sh) installe ESO, crée dans Vault le rôle, la
politique et un mot de passe **tiré au hasard** (jamais affiché), puis
déploie la boutique dans le **labo complet** sans aucun Secret écrit. Il
s'appuie sur [`vault.sh`](../vault.sh), qui parle à Vault par son API avec
le jeton du labo, sans l'écrire. Sortie complète :
[`resultats.txt`](resultats.txt).

**Où est le mot de passe aujourd'hui ?**

```text
== 1. Où est le mot de passe aujourd'hui ?
$ git -C . grep -l moulin-a-cafe-1923 -- content | wc -l
14
  (des fichiers suivis par git, sur GitHub, lisibles par tous)
```

**Le mot de passe, dans Vault** :

```text
== 2. Le mot de passe, dans Vault
  politique boutique-lecture et rôle boutique créés dans Vault
  secret/boutique/postgres, version 1
  versions : 1, la plus récente créée le 2026-12-15T06:54:58
```

Vault garde chaque **version** du secret : une rotation (page suivante) en
crée une nouvelle, et l'on peut revenir à la précédente.

**ESO le recopie en Secret Kubernetes** :

```text
== 3. ESO le recopie en Secret Kubernetes
  Secret postgres créé 1 s après l'ExternalSecret
$ kubectl -n boutique get secretstore
NAME    AGE   STATUS   CAPABILITIES   READY
vault   1s    Valid    ReadWrite      True
$ kubectl -n boutique get externalsecret
NAME       STORETYPE     STORE   REFRESH INTERVAL   STATUS         READY   LAST
SYNC
postgres   SecretStore   vault   15s                SecretSynced   True    0s
$ kubectl -n boutique get secret postgres -o \
    jsonpath='{.metadata.ownerReferences[0].kind}/{.metadata.ownerReferences[0 \
    ].name} ; clés : {.data}' | sed -E \
    's/"password":"[^"]*"/"password":(masqué)/'
ExternalSecret/postgres ; clés : {"password":(masqué)}
```

Le SecretStore est `Valid` : ESO a obtenu de Vault un jeton pour le rôle
`boutique`. Une seconde plus tard, le Secret `postgres` existe, propriété de
l'ExternalSecret : supprimer l'ExternalSecret le supprimerait.

**La boutique et PostgreSQL, sans Secret dans leurs manifestes** :

```text
== 4. La boutique et PostgreSQL, sans Secret dans leurs manifestes
  /readyz : {"statut":"prêt"}
  /produits : 200
$ grep -c moulin-a-cafe-1923 ../secretstore.yaml ../externalsecret.yaml
../secretstore.yaml:0
../externalsecret.yaml:0
```

La boutique et PostgreSQL n'ont pas changé : ils lisent un Secret
`postgres`, comme depuis le chapitre III.1. Mais ce Secret n'est plus dans
git : ce qui y reste, le SecretStore et l'ExternalSecret, ne contient aucun
mot de passe, et peut être relu, publié, appliqué par Argo CD.

> [!NOTE]
> Le Secret Kubernetes existe toujours, dans etcd : qui peut lire les
> Secrets de l'espace de noms lit le mot de passe (chapitre IV.4.2). ESO
> sort le secret de **git**, pas du **cluster** ; le chiffrement d'etcd
> (*encryption at rest*) et le RBAC restent nécessaires.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Supprimer l'ExternalSecret. Que devient le Secret `postgres` ? Et avec
   `creationPolicy: Orphan` ?
3. Ajouter à l'ExternalSecret une seconde clé, `PGUSER`, lue dans le même
   secret de Vault. Que faut-il écrire dans Vault ?
