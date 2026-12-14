---
title: "V.1.1 Kustomize : une base, des déclinaisons"
weight: 1
---

# V.1.1 Kustomize : une base, des déclinaisons

## Un manifeste, trois environnements

Jusqu'ici, chaque chapitre appliquait ses manifestes tels quels. En vrai,
la boutique tourne en plusieurs exemplaires : la **recette**, où l'équipe
essaie la prochaine version avec un journal détaillé, et la
**production**, avec trois copies et plus de mémoire. Copier les manifestes
par environnement, c'est les voir diverger au premier correctif oublié.

**Kustomize**, intégré à `kubectl` (`kubectl kustomize`, `kubectl apply
-k`), part d'une **base**, faite de manifestes ordinaires, et lui applique
des **déclinaisons** (*overlays*), qui ne disent que ce qui change : un
espace de noms, un nombre de copies, une image, un patch. Pas de gabarit,
pas de variable : chaque fichier reste un manifeste valide, lisible tel
quel.

![Une base (boutique, PostgreSQL, ConfigMap et Secret générés) et deux déclinaisons, recette et production ; la ConfigMap générée prend un suffixe calculé sur son contenu](kustomize.svg)

La déclinaison de production ([`overlays/production`](overlays/production/kustomization.yaml)) :

```yaml
namespace: boutique-production
resources:
  - ../../base
  - espace.yaml
replicas:
  - name: boutique
    count: 3
images:
  - name: ghcr.io/laurentpoirierfr/boutique
    newTag: 0.3.0               # la version livrée ; la recette essaie la 0.4.0
patches:
  - path: memoire.yaml
```

La base ([`base/kustomization.yaml`](base/kustomization.yaml)) **génère**
la configuration de la boutique, au lieu de l'écrire en ConfigMap :

```yaml
configMapGenerator:             # une ConfigMap, nommée d'après son contenu
  - name: boutique-config
    literals:
      - PGHOST=postgres
      - PGUSER=postgres
      - LOG_LEVEL=INFO
```

## La démonstration

Le script [`demo.sh`](demo.sh) rend les deux déclinaisons, les compare,
applique la recette au **labo complet**, puis y change une valeur. Sortie
complète : [`resultats.txt`](resultats.txt).

**Ce que produit chaque déclinaison** :

```text
== 1. Ce que produit chaque déclinaison
$ kubectl kustomize overlays/recette | grep '^kind:' | sort | uniq -c
      1 kind: ConfigMap
      2 kind: Deployment
      1 kind: Namespace
      1 kind: PersistentVolumeClaim
      1 kind: Secret
      2 kind: Service
ce qui distingue la production de la recette :
  <     environnement: recette
  <         image: ghcr.io/laurentpoirierfr/boutique:0.4.0
  <   LOG_LEVEL: DEBUG
  <             memory: 128Mi
  <             memory: 64Mi
  <             name: boutique-config-74m22g4g74
  <   name: boutique-config-74m22g4g74
  <   namespace: boutique-recette
  <   PANNES_SIMULEES: oui
  <   replicas: 1
  >     environnement: production
  >         image: ghcr.io/laurentpoirierfr/boutique:0.3.0
  >   LOG_LEVEL: INFO
  >             memory: 128Mi
  >             memory: 256Mi
  >             name: boutique-config-745m8b9k74
  >   name: boutique-config-745m8b9k74
  >   namespace: boutique-production
  >   replicas: 3
```

Huit objets, et ce qui distingue les deux environnements tient en une
poignée de lignes : l'espace de noms, les copies, l'image, la mémoire, le
journal. Et le **nom de la ConfigMap** : Kustomize lui ajoute un suffixe
calculé sur son contenu, différent pour chaque environnement.

**La recette, appliquée** :

```text
== 2. La recette, appliquée
$ kubectl apply -k overlays/recette
namespace/boutique-recette created
configmap/boutique-config-74m22g4g74 created
secret/postgres-mf8h95bctc created
service/boutique created
service/postgres created
persistentvolumeclaim/postgres created
deployment.apps/boutique created
deployment.apps/postgres created
$ kubectl -n boutique-recette get configmaps -l \
    app.kubernetes.io/part-of=boutique
NAME                         DATA   AGE
boutique-config-74m22g4g74   4      33s
  boutique-74fb64cdb6-2jhjr   boutique-config-74m22g4g74
```

**Une valeur change** :

```text
== 3. LOG_LEVEL passe à WARN dans la recette
$ kubectl apply -k $tmp/k/overlays/recette | grep -E \
    'configmap|deployment.apps/boutique'
configmap/boutique-config-b59f6ttgbt created
deployment.apps/boutique configured
$ kubectl -n boutique-recette get configmaps -l \
    app.kubernetes.io/part-of=boutique
NAME                         DATA   AGE
boutique-config-74m22g4g74   4      42s
boutique-config-b59f6ttgbt   4      8s
  boutique-676bf5bfd4-4f2f5   boutique-config-b59f6ttgbt
```

`LOG_LEVEL` passe à `WARN` (dans une copie de la déclinaison, `$tmp`) : la
ConfigMap change de contenu, donc de **nom**. Le Deployment, qui cite ce
nom, change lui aussi, et Kubernetes remplace le pod, qui lit la nouvelle
configuration. C'est la réponse au piège du chapitre III.1.3, où une
ConfigMap modifiée laissait les pods sur l'ancienne valeur : ici, un
changement de configuration **est** un déploiement, progressif et
réversible. L'ancienne ConfigMap reste derrière (`74m22g4g74`) : Kustomize
n'efface rien, un `kubectl apply --prune` ou un outil comme Argo CD
(chapitre V.3) s'en charge.

> [!TIP]
> `kubectl kustomize overlays/production | kubectl diff -f -` montre, avant
> tout déploiement, ce que la production va recevoir : la commande à lancer
> en revue de code, à côté du changement.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter une déclinaison `preproduction` : deux copies, l'image de la
   production, le journal de la recette. Combien de lignes faut-il ?
3. Remplacer, dans la base, `configMapGenerator` par une ConfigMap
   ordinaire, et rejouer l'étape 3. Le pod redémarre-t-il ?
