---
title: "III.1.2 Ce que protège un Secret"
weight: 2
---

# III.1.2 Ce que protège un Secret

## Un ConfigMap à part

Un **Secret** ressemble à un ConfigMap : des paires clé-valeur, données à un
pod en variables ou en fichiers. Ce qui change, c'est la façon dont Kubernetes
le traite : un droit d'accès à part (`secrets` n'est pas `configmaps`), des
fichiers montés en mémoire (tmpfs) sur les nœuds, jamais écrits sur leur
disque, et un chiffrement possible dans etcd. Celui de la base, dans
[`boutique.yaml`](../configmap/boutique.yaml) :

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: postgres
  namespace: boutique
type: Opaque
stringData:                       # en clair ici ; l'API le rend en base64
  password: moulin-a-cafe-1923    # à sortir de git : chapitre V.5
```

La base et la boutique le lisent toutes deux par référence, sans que le mot de
passe apparaisse dans leur Deployment :

```yaml
            - name: PGPASSWORD
              valueFrom:
                secretKeyRef:
                  name: postgres
                  key: password
```

![Le mot de passe est lisible dans le fichier, l'API, le pod, et dans etcd sauf chiffrement ; il se lit avec get secrets, ou en créant un pod](secret.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique dans le labo complet, avec
deux comptes de service ([`droits.yaml`](droits.yaml)), puis cherche le mot de
passe partout où il passe. Il installe aussi le Secret dans le **labo léger**,
pour comparer leurs bases etcd. Sortie complète :
[`resultats.txt`](resultats.txt).

**Le Secret, vu par l'API** :

```text
data.password : bW91bGluLWEtY2FmZS0xOTIz
base64 -d     : moulin-a-cafe-1923
```

L'API rend les valeurs en **base64**. C'est un codage, pas un chiffrement :
il sert à transporter n'importe quels octets dans du JSON, et se défait sans
clé. Quiconque peut lire le Secret lit le mot de passe.

**Qui peut le lire** :

```text
  lecteur    get secrets     no
  lecteur    get configmaps  yes
  lecteur    create pods     no
  deployeur  get secrets     no
  deployeur  get configmaps  no
  deployeur  create pods     yes
deployeur crée un pod qui affiche le Secret :
  mot de passe : moulin-a-cafe-1923
```

`lecteur` a le rôle `view`, fourni par Kubernetes : il lit tout l'espace de
noms, **sauf les Secrets**. `deployeur` n'a aucun droit sur les Secrets, mais
peut créer des pods ; il en crée un qui reçoit le Secret en variable et
l'affiche. Le droit de créer un pod dans un espace de noms vaut donc celui de
lire **tous ses Secrets** : un pod peut monter n'importe lequel d'entre eux.
C'est vrai aussi de qui peut créer un Deployment, un Job, ou modifier ceux qui
existent.

**Dans etcd**, la base de données du cluster ([chapitre
II.1](../../../fondations/architecture/)), lue directement, sans passer par
l'API :

```text
le début de la valeur stockée (en points : les octets non imprimables)
labo léger (minikube) :
  k8s.....v1..Secret........postgres....boutique".
  le mot de passe y est lisible : oui
labo complet (kubeadm, KMS Vault) :
  k8s:enc:kms:v2:vault-kubernetes-kms:...?...3.8..
  le mot de passe y est lisible : non
```

Le labo léger stocke le Secret **tel quel** : quiconque copie le disque
d'etcd, ou l'une de ses sauvegardes, a le mot de passe. Le labo complet le
**chiffre** avant de l'écrire : le préfixe dit que le serveur d'API a confié le
chiffrement à un plugin **KMS**, ici adossé au Vault du nœud `storage`, qui
garde la clé hors du cluster. Le chiffrement au repos n'est **pas activé par
défaut** ; c'est une option du serveur d'API (`--encryption-provider-config`),
que les clusters gérés par un fournisseur de cloud proposent, et qu'un cluster
installé soi-même doit configurer.

> [!WARNING]
> Un Secret Kubernetes protège bien moins qu'on ne le croit : il n'est ni
> chiffré par l'API, ni à l'abri de qui peut créer un pod, ni chiffré dans
> etcd sans configuration. Ce qu'il apporte, c'est un **droit d'accès à part**
> et un traitement plus prudent sur les nœuds. Et le pire endroit pour un mot
> de passe reste le fichier YAML dans git : le chapitre V.5 le sortira de là,
> avec External Secrets et Vault.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Donner à `lecteur` le rôle `edit` au lieu de `view` (`roleRef.name: edit`).
   Que répond `kubectl auth can-i get secrets` ?
3. Le mot de passe apparaît-il dans `kubectl describe pod` d'une copie de la
   boutique ? Et dans `kubectl get pod -o yaml` ? Pourquoi ?

La [page suivante](../changement/) change la configuration en production.
