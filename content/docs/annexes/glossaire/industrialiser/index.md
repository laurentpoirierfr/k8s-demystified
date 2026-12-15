---
title: "A.3 Industrialiser"
weight: 3
---

# A.3 Industrialiser

Les termes de la partie V : paqueter la boutique, la déployer depuis git,
garder ses secrets hors de git, et choisir où faire tourner le cluster.

## Paqueter : Helm, Kustomize, Helmfile

- **`appVersion`, `version`** : la version de l'application, et celle du
  chart lui-même ; elles avancent séparément.
  [V.1](../../../industrialisation/helm-kustomize/)
- **Base, overlay** : pour Kustomize, les manifestes communs, et ce qu'un
  environnement y change (patches, images, répliques).
  [V.1](../../../industrialisation/helm-kustomize/)
- **Chart** : un paquet Helm : des gabarits de manifestes et leurs valeurs
  par défaut. [V.1](../../../industrialisation/helm-kustomize/)
- **Gabarit** (template) : un manifeste à trous, rempli par Helm avec les
  valeurs. [V.1](../../../industrialisation/helm-kustomize/)
- **Helmfile** : un fichier qui décrit toutes les releases d'un
  environnement, leurs valeurs et leur ordre (`needs`) ; `helmfile apply`
  les met en conformité. [V.2](../../../industrialisation/helmfile/)
- **Kustomize** : assemble des manifestes YAML sans gabarit, par
  superposition ; intégré à `kubectl` (`kubectl apply -k`).
  [V.1](../../../industrialisation/helm-kustomize/)
- **Release** : un chart installé sous un nom ; Helm en garde l'historique,
  qui permet `helm rollback`. [V.1](../../../industrialisation/helm-kustomize/)
- **Valeurs** (values) : les réglages d'un chart, par fichier ou par
  `--set`. [V.1](../../../industrialisation/helm-kustomize/)

## Livrer : CI/CD et GitOps

- **Application** : l'objet d'Argo CD qui relie un dossier d'un dépôt git
  à un espace de noms d'un cluster. [V.3](../../../industrialisation/gitops/)
- **Argo CD** : l'outil GitOps des chapitres V.3 et V.6, avec interface
  web. [V.3](../../../industrialisation/gitops/)
- **CI** (intégration continue) : construire, tester et publier l'image à
  chaque commit (GitHub Actions). [V.3](../../../industrialisation/gitops/)
- **CD** (déploiement continu) : mettre la nouvelle version en service sans
  geste manuel. [V.3](../../../industrialisation/gitops/)
- **Dépôt de déploiement** : le dépôt git qui décrit ce qui doit tourner,
  séparé du code. [V.3](../../../industrialisation/gitops/)
- **Dérive** (drift) : un écart entre le cluster et git, laissé par une
  modification à la main. [V.3](../../../industrialisation/gitops/)
- **GitOps** : git est la seule source de vérité ; un outil dans le cluster
  l'y conforme en permanence. [V.3](../../../industrialisation/gitops/)
- **`OutOfSync`, `Synced`** : l'état d'une Application, selon que le
  cluster diffère de git ou non. [V.3](../../../industrialisation/gitops/)
- **Plugin de gestion de configuration** (CMP) : un conteneur ajouté à
  Argo CD pour rendre ce qu'il ne sait pas lire, comme un helmfile.
  [V.6](../../../industrialisation/argocd-helmfile/)
- **`prune`** : supprimer du cluster ce qui a disparu de git.
  [V.3](../../../industrialisation/gitops/)
- **`selfHeal`** : défaire aussitôt une dérive.
  [V.3](../../../industrialisation/gitops/)
- **Vague de synchronisation** (sync wave) : l'ordre dans lequel Argo CD
  applique les objets. [V.6](../../../industrialisation/argocd-helmfile/)

## Flux

- **`dependsOn`** : faire attendre une Kustomization ou une HelmRelease
  qu'une autre soit prête. [V.7](../../../industrialisation/flux/)
- **Flux** : l'autre outil GitOps : des contrôleurs et des ressources, sans
  interface. [V.7](../../../industrialisation/flux/)
- **GitRepository, OCIRepository** : les sources de Flux : un dépôt git, un
  artefact d'un registre OCI. [V.7](../../../industrialisation/flux/)
- **HelmRelease** : l'objet de Flux qui installe un chart par Helm, avec
  ses releases et son rollback. [V.7](../../../industrialisation/flux/)
- **Kustomization (de Flux)** : l'objet de Flux qui applique un dossier
  d'une source ; à ne pas confondre avec le fichier `kustomization.yaml` de
  Kustomize. [V.7](../../../industrialisation/flux/)
- **Intervalle** : la période à laquelle Flux relit sa source et réapplique.
  [V.7](../../../industrialisation/flux/)
- **`suspend`** : mettre en pause la réconciliation d'un objet de Flux.
  [V.7](../../../industrialisation/flux/)

## Secrets externes

- **Coffre** (Vault, Secrets Manager, Key Vault…) : le système qui garde
  les secrets hors de git, avec droits, versions et audit.
  [V.5](../../../industrialisation/external-secrets/)
- **External Secrets Operator** (ESO) : recopie des secrets d'un coffre en
  Secrets Kubernetes. [V.5](../../../industrialisation/external-secrets/)
- **ExternalSecret** : quelle clé du coffre recopier, dans quel Secret, et
  tous les combien (`refreshInterval`).
  [V.5](../../../industrialisation/external-secrets/)
- **SecretStore, ClusterSecretStore** : comment joindre le coffre et s'y
  authentifier, pour un espace de noms ou pour tout le cluster.
  [V.5](../../../industrialisation/external-secrets/)
- **Vault Secrets Operator** (VSO) : l'opérateur de HashiCorp, propre à
  Vault, qui fait le même travail. [V.5](../../../industrialisation/external-secrets/)

## Cloud

- **EKS, AKS, GKE** : les Kubernetes managés d'AWS, d'Azure et de Google.
  [V.4](../../../industrialisation/cloud/)
- **IRSA, Pod Identity, Workload Identity** : relier un ServiceAccount à
  une identité du cloud, sans mot de passe.
  [V.4](../../../industrialisation/cloud/)
- **Managé** : le plan de contrôle est fourni et exploité par le cloud.
  [V.4](../../../industrialisation/cloud/)
- **Node pool, node group** : un groupe de nœuds identiques d'un cluster
  managé, que l'on agrandit ou remplace ensemble.
  [V.4](../../../industrialisation/cloud/)
- **On-premise** : le cluster tourne sur ses propres machines, plan de
  contrôle compris. [V.4](../../../industrialisation/cloud/)

## Dans le labo

Le script [`demo.sh`](demo.sh) lit, dans le **labo complet**, les objets de
cette page. Sortie complète : [`resultats.txt`](resultats.txt).

```text
== 1. Argo CD
  OBJET                    COURT    API                              ESPACE
  Application              app      argoproj.io/v1alpha1             oui
  ApplicationSet           appset   argoproj.io/v1alpha1             oui
  AppProject               appproj  argoproj.io/v1alpha1             oui
```

```text
== 2. Flux
  OBJET                    COURT    API                              ESPACE
  GitRepository            gitrepo  source.toolkit.fluxcd.io/v1      oui
  OCIRepository            ocirepo  source.toolkit.fluxcd.io/v1      oui
  HelmRepository           helmrepo source.toolkit.fluxcd.io/v1      oui
  Kustomization            ks       kustomize.toolkit.fluxcd.io/v1   oui
  HelmRelease              hr       helm.toolkit.fluxcd.io/v2        oui
```

```text
== 3. Secrets externes
  OBJET                    COURT    API                              ESPACE
  SecretStore              ss       external-secrets.io/v1           oui
  ClusterSecretStore       css      external-secrets.io/v1           non
  ExternalSecret           es       external-secrets.io/v1           oui
  VaultStaticSecret        -        secrets.hashicorp.com/v1beta1    oui
```

Helm, Kustomize et Helmfile n'apparaissent pas : ce sont des outils qui
produisent des manifestes, pas des objets du cluster. Une release Helm se
retrouve pourtant dans le cluster, sous forme de Secrets
`sh.helm.release.v1.<nom>.v<révision>` dans son espace de noms.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. `kubectl get ks` et `kubectl get kustomizations` désignent-ils la même
   chose ? Et `kubectl get app` ?
3. Trouver les Secrets de releases Helm du labo : `kubectl get secrets -A
   --field-selector type=helm.sh/release.v1`.
