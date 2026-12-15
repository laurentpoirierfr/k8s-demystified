---
title: "V.7.1 Flux : des contrôleurs et des ressources"
weight: 1
---

# V.7.1 Flux : des contrôleurs et des ressources

## L'autre GitOps

Argo CD (chapitre V.3) est une application : une interface web, une
authentification, un objet `Application` qui réunit tout. **Flux** fait le
même travail, suivre un dépôt et y conformer le cluster, sans interface :
une poignée de **contrôleurs**, chacun spécialisé, qui se parlent par des
ressources Kubernetes. Il a sa ligne de commande, `flux`, mais tout ce
qu'elle fait passe par l'API de Kubernetes ; le livre s'en passe, et
n'utilise que `kubectl`.

![source-controller lit Gitea et le registre OCI ; kustomize-controller applique une Kustomization, helm-controller installe une HelmRelease ; tous deux réappliquent à chaque intervalle](flux.svg)

Le chemin d'Argo CD tient dans une Application ; celui de Flux se découpe en
deux objets. La **source**, d'abord ([`source.yaml`](../source.yaml)) :

```yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: GitRepository
metadata:
  name: boutique
  namespace: flux-system
spec:
  interval: 1m                    # relire le dépôt toutes les minutes
  url: https://gitea.lab.internal:3000/labadmin/boutique-flux.git
  ref:
    branch: main
  secretRef:
    name: depot-boutique          # username, password, ca.crt : hors de git
```

Puis **ce qu'on en fait** : ici, une Kustomization de Flux
([`recette.yaml`](../recette.yaml)), à ne pas confondre avec le fichier
`kustomization.yaml` de Kustomize qu'elle reconstruit :

```yaml
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: boutique-recette
  namespace: flux-system
spec:
  interval: 1m                    # réappliquer, et corriger la dérive
  sourceRef:
    kind: GitRepository
    name: boutique
  path: ./kustomize/overlays/recette   # la déclinaison du chapitre V.1
  prune: true                     # supprimer ce qui n'est plus dans git
  wait: true                      # prêt quand les objets sont prêts
  timeout: 5m
```

Une même source peut servir dix Kustomizations, ou des HelmReleases (page
suivante) : la recette et la production lisent le même dépôt, chacune son
dossier.

## La démonstration

Le script [`demo.sh`](demo.sh) installe Flux dans le **labo complet** par
[`flux.sh`](../flux.sh) : le manifeste d'installation de la version figée
dans `versions.env`, vérifié par son empreinte, appliqué par `kubectl`. Il
crée ensuite dans Gitea un dépôt avec la recette Kustomize du chapitre V.1,
par [`commun.sh`](../commun.sh). Sortie complète :
[`resultats.txt`](resultats.txt).

```text
Flux v2.10.2 : 7 contrôleurs prêts
```

**Flux dans le labo** :

```text
== 1. Flux dans le labo
  helm-controller              helm-controller:v1.7.3
  image-automation-controller  image-automation-controller:v1.3.1
  image-reflector-controller   image-reflector-controller:v1.3.1
  kustomize-controller         kustomize-controller:v1.10.3
  notification-controller      notification-controller:v1.10.2
  source-controller            source-controller:v1.10.3
  source-watcher               source-watcher:v2.3.2
  ressources de Flux : 14, dont :
    GitRepository, HelmRelease, Kustomization, OCIRepository
```

Sept contrôleurs : les sources, Kustomize, Helm, les notifications
(webhooks entrants, alertes sortantes), et l'automatisation des images
(suivre un registre, écrire le nouveau tag dans git).

**Une source et une Kustomization** :

```text
== 2. Une source et une Kustomization
  GitRepository : Ready=True (Succeeded), révision 40e4250 ; 2 s
  Kustomization : Ready=True (ReconciliationSucceeded), révision 40e4250 ; 43 s
  boutique 1/1
  postgres 1/1
```

La source est prête en quelques secondes ; la Kustomization l'est quand ses
objets le sont (`wait: true`), une vingtaine à une quarantaine de secondes
selon les passages.

**Un commit change la recette** :

```text
== 3. Un commit change la recette
  sans rien faire : appliqué 25 s après le push (copies : 2)
  Flux prévenu : appliqué 3 s après le push (copies : 1)
```

Sans rien faire, Flux trouve le commit à la relecture suivante de la source
(`interval: 1m`), puis l'applique à la réconciliation suivante de la
Kustomization : entre quelques secondes et deux minutes, selon le moment du
push (25 et 44 s sur deux passages). Prévenu, il l'applique en 2 à 3 s.
Le script fait ce que ferait `flux reconcile`, ou un webhook de Gitea reçu
par le notification-controller : une annotation
`reconcile.fluxcd.io/requestedAt`.

**Une dérive à la main** :

```text
== 4. Une dérive à la main
$ kubectl -n boutique-recette scale deployment boutique --replicas=3
  remise à 1 copie 62 s plus tard, à la réconciliation suivante
```

Flux corrige la dérive, mais **à son rythme** : il réapplique tout à chaque
intervalle, sans surveiller les objets entre-temps. Argo CD, avec `selfHeal`,
la défaisait en une seconde (chapitre V.3.3) : il observe les objets qu'il
gère. Un intervalle plus court rapproche Flux d'Argo CD, au prix de plus
d'appels au serveur d'API.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Supprimer le Deployment `postgres` à la main. Combien de temps avant que
   Flux le recrée ?
3. Retirer `postgres.yaml` de la base, dans le dépôt. Que fait `prune: true` ?
