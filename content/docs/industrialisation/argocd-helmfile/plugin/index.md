---
title: "V.6.1 Un plugin pour lire un helmfile"
weight: 1
---

# V.6.1 Un plugin pour lire un helmfile

## Argo CD ne connaît pas Helmfile

Le chapitre V.2 décrivait tout l'environnement de la boutique en un fichier,
le helmfile : la boutique (le chart du chapitre V.1), sa vitrine (podinfo, un
chart tiers), leurs valeurs, leur ordre. Le chapitre V.3 confiait le
déploiement à Argo CD, qui suit un dépôt git et corrige la dérive. Mais Argo
CD ne sait lire que trois formes : des manifestes, une déclinaison
Kustomize, un chart Helm. Un helmfile n'en est aucune.

Pour tout le reste, Argo CD a des **plugins de gestion de configuration**
(*Config Management Plugins*, CMP) : un conteneur ajouté au pod
`argocd-repo-server`, qui reçoit le dossier d'une Application et rend, sur
sa sortie standard, les manifestes à appliquer. Pour Helmfile, ce rendu
existe déjà : `helmfile template`.

![Le repo-server récupère le dépôt et transmet le dossier au conteneur annexe helmfile, qui rend les manifestes par helmfile template ; l'application-controller les applique : des objets, sans release Helm](plugin.svg)

Le plugin tient en quelques lignes ([`plugin.yaml`](../../../annexes/argocd-helmfile/plugin.yaml)) :

```yaml
spec:
  discover:                   # un dossier avec ce fichier est pour moi
    fileName: helmfile.yaml.gotmpl
  generate:                   # les manifestes, sur la sortie standard
    command: [sh, -c]
    args:                     # ENVIRONNEMENT : donné par l'Application
      - >-
        helmfile --environment "${ARGOCD_ENV_ENVIRONNEMENT:-recette}"
        template --quiet --skip-tests --include-crds
```

Le conteneur est l'**image officielle de Helmfile**, figée par son empreinte,
lancée par `argocd-cmp-server`, le petit serveur que fournit Argo CD. Son
installation, et ses pièges, sont l'objet de l'[annexe
F](../../../annexes/argocd-helmfile/) ; ce chapitre s'en sert. Côté
Application, deux changements par rapport au chapitre V.3
([`application.yaml`](../application.yaml)) :

```yaml
  source:
    path: helmfile                # le dossier du helmfile.yaml.gotmpl
    plugin:
      name: helmfile              # le plugin de l'annexe F
      env:
        - name: ENVIRONNEMENT     # lu par le plugin : ARGOCD_ENV_ENVIRONNEMENT
          value: recette
```

Argo CD préfixe chaque variable de l'Application par `ARGOCD_ENV_` : une
Application ne peut pas écraser les variables du conteneur lui-même.

## La démonstration

Le script [`demo.sh`](demo.sh) crée dans le Gitea du **labo complet** un
dépôt avec le helmfile du chapitre V.2 et le chart du chapitre V.1, puis
l'Application de la recette. Il s'appuie sur [`commun.sh`](../commun.sh),
qui lit le mot de passe de Gitea dans Vault sans l'écrire. Sortie complète :
[`resultats.txt`](resultats.txt).

**Le plugin, dans le repo-server** :

```text
== 1. Le plugin, dans le repo-server
$ kubectl -n argocd get deploy argocd-repo-server -o jsonpath='{range \
    .spec.template.spec.containers[*]}{.name} {.image}{"\n"}{end}' | sed -E \
    's/@sha256:(.{12}).*/@sha256:\1…/'
helmfile ghcr.io/helmfile/helmfile:v1.8.3@sha256:4b48dff92783…
argocd-repo-server quay.io/argoproj/argocd:v3.6.2
  journal du conteneur helmfile :
    argocd-cmp-server v3.6.2 serving on …/plugins/helmfile.sock
```

**Le dépôt : le helmfile et son chart** :

```text
== 2. Le dépôt : le helmfile et son chart
$ find . -type f | sort
  helmfile/environnements/production.yaml
  helmfile/environnements/recette.yaml
  helmfile/helmfile.yaml.gotmpl
  helm-kustomize/helm/boutique/Chart.yaml
  helm-kustomize/helm/boutique/templates/boutique.yaml
  helm-kustomize/helm/boutique/templates/configmap.yaml
  helm-kustomize/helm/boutique/templates/_helpers.tpl
  helm-kustomize/helm/boutique/templates/postgres.yaml
  helm-kustomize/helm/boutique/values.yaml
  helm-kustomize/helm/values-production.yaml
  helm-kustomize/helm/values-recette.yaml
```

Le dépôt range les fichiers comme le livre : le helmfile cite son chart par
`../helm-kustomize/helm/boutique`. Le plugin reçoit **tout le dépôt**, et
se place dans le dossier de l'Application : les chemins relatifs marchent.

**L'Application, et sa première synchronisation** :

```text
== 3. L'Application, et sa première synchronisation
  boutique-recette : Synced, Healthy, révision dd7736a ; 52 s après sa création
  type de source : Plugin ; successfully synced (all tasks run)
```

Le type de source est `Plugin`. La première synchronisation a pris de 36 à
135 s selon les passages : le temps de récupérer le chart de la vitrine sur
ghcr.io, puis de démarrer PostgreSQL et la boutique.

**Ce qui tourne, et ce que Helm en sait** :

```text
== 4. Ce qui tourne, et ce que Helm en sait
$ kubectl -n boutique-recette get deployments
NAME                READY   UP-TO-DATE   AVAILABLE   AGE
boutique            1/1     1            1           48s
boutique-postgres   1/1     1            1           48s
vitrine-podinfo     1/1     1            1           48s
$ kubectl -n boutique-recette get deploy vitrine-podinfo -o \
    jsonpath='{.metadata.labels.app\.kubernetes\.io/managed-by}{"\n"}'
Helm
$ helm list -n boutique-recette
NAME	NAMESPACE	REVISION	UPDATED	STATUS	CHART	APP VERSION
$ kubectl -n boutique-recette get secrets -l owner=helm
No resources found in boutique-recette namespace.
```

Tout tourne, mais **Helm ne sait rien** : pas de release, pas de Secret
`owner=helm` où Helm range son historique. Les objets portent l'étiquette
`managed-by: Helm`, écrite par le chart, mais c'est Argo CD qui les a
appliqués. `helmfile template` ne fait que rendre ; l'installation est celle
d'Argo CD. La page V.6.3 en tire les conséquences.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Retirer `plugin.name` de l'Application : grâce à `discover`, Argo CD
   trouve-t-il le plugin tout seul ?
3. Lancer `helmfile -e recette template` sur le poste, dans
   `content/docs/industrialisation/helmfile/`, et compter les objets rendus.
   Combien en suit l'Application ?
