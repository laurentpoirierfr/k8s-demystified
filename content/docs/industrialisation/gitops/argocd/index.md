---
title: "V.3.2 Argo CD : le dépôt décrit, le cluster suit"
weight: 2
---

# V.3.2 Argo CD : le dépôt décrit, le cluster suit

## Le GitOps

Le **GitOps** pousse le modèle déclaratif (chapitre II.2) jusqu'au bout :
l'état voulu d'un environnement vit dans un **dépôt git**, et un agent,
dans le cluster, l'y applique **en continu**. On ne déploie plus par
`kubectl apply` ou `helmfile apply` depuis un poste : on **commite**. Le
dépôt devient l'historique de la production (qui a changé quoi, quand,
pourquoi), la revue de code devient la revue des déploiements, et
personne n'a besoin d'un accès en écriture au cluster.

**Argo CD**, installé dans le labo, est cet agent. Une **Application** lui
dit quel dépôt suivre, quel chemin, et où l'appliquer
([`application.yaml`](../application.yaml)) :

```yaml
spec:
  source:
    repoURL: https://gitea.lab.internal:3000/labadmin/boutique-deploiement.git
    targetRevision: main          # la branche suivie
    path: overlays/recette        # une déclinaison Kustomize (chapitre V.1)
  destination:
    server: https://kubernetes.default.svc   # le cluster où tourne Argo CD
    namespace: boutique-recette
  syncPolicy:
    automated:                    # appliquer chaque commit, sans attendre
      prune: true                 # supprimer ce qui n'est plus dans git
      selfHeal: false             # corriger la dérive : page V.3.3
```

Le dépôt de déploiement vit dans le **Gitea** du labo, sur la machine
`storage`, hors du cluster : privé, il contient la base et la recette
Kustomize du chapitre V.1. Argo CD s'y connecte avec des identifiants rangés
dans un Secret, hors de git ; l'autorité du certificat de Gitea est déjà
connue d'Argo CD dans le labo.

## La démonstration

Le script [`demo.sh`](demo.sh) crée le dépôt dans Gitea, déclare
l'Application, puis commite deux changements. Il s'appuie sur
[`commun.sh`](../commun.sh), qui lit le mot de passe de Gitea dans Vault
sans jamais l'écrire. Sortie complète : [`resultats.txt`](resultats.txt).

**Le dépôt de déploiement** :

```text
== 1. Le dépôt de déploiement, dans Gitea
  labadmin/boutique-deploiement, privé : True, branche main
$ git log --oneline
  b188e47 Recette de la boutique : la base et sa déclinaison
$ find . -name '*.yaml'
  base/boutique.yaml
  base/kustomization.yaml
  base/postgres.yaml
  overlays/recette/espace.yaml
  overlays/recette/kustomization.yaml
```

**L'Application Argo CD** :

```text
== 2. L'Application Argo CD
  boutique-recette : Synced, Healthy, révision b188e47 ; 35 s après sa création
  boutique   1     ghcr.io/laurentpoirierfr/boutique:0.4.0
  postgres   1     docker.io/library/postgres:18-alpine
```

En une trentaine de secondes, Argo CD a lu le dépôt, rendu la déclinaison
Kustomize, créé l'espace de noms et ses objets, et attendu que tout soit
sain : `Synced` (le cluster est conforme au commit), `Healthy` (les objets
fonctionnent).

**Un commit change la recette ; Argo CD est prévenu** :

```text
== 3. Un commit change la recette ; Argo CD est prévenu
$ git show --stat HEAD
  09b97b3 Recette : deux copies, journal en WARN
  overlays/recette/kustomization.yaml | 5 ++++-
  1 file changed, 4 insertions(+), 1 deletion(-)
  boutique-recette : Synced, Healthy, révision 09b97b3 ; 6 s après le push
  boutique : 2 copies prêtes, LOG_LEVEL=WARN
```

Un commit, deux copies et le journal en `WARN` : quelques secondes après le
`push`, le cluster a suivi. Le script prévient Argo CD (une annotation
`refresh`), comme le ferait un **webhook** de Gitea à chaque `push`.

**Un autre commit, sans prévenir Argo CD** :

```text
== 4. Un autre commit, sans prévenir Argo CD
  boutique-recette : Synced, Healthy, révision 032b8f1 ; 413 s après le push
  relecture périodique du dépôt : 180s, la valeur par défaut
```

Sans webhook, Argo CD relit le dépôt de lui-même toutes les 3 minutes :
413 s sur ce passage, 183 s sur un autre. Pour un environnement de recette,
c'est souvent assez ; pour livrer sans attendre, on branche le webhook.

> [!NOTE]
> Argo CD sait lire, dans un dépôt, des manifestes bruts, des déclinaisons
> Kustomize ou des charts Helm (chapitre V.1). Et l'Application elle-même se
> range dans git : une Application qui en déclare d'autres (le motif *app of
> apps*), ou un ApplicationSet qui en fabrique une par environnement. Flux,
> l'autre outil GitOps de la CNCF, suit les mêmes principes.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ouvrir l'interface d'Argo CD (`https://argocd.lab.internal`, annexe C.2)
   pendant un passage du script : que montre-t-elle de l'Application ?
3. Ajouter une seconde Application, `boutique-production`, sur
   `overlays/production`. Faut-il un second dépôt ?
