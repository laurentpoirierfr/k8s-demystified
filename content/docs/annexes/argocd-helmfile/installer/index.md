---
title: "F.1 Installer le plugin"
weight: 1
---

# F.1 Installer le plugin

## Trois pièces

Un plugin d'Argo CD est un **conteneur annexe** du pod `argocd-repo-server`.
Trois pièces suffisent :

1. **La configuration du plugin** ([`plugin.yaml`](../plugin.yaml)), une
   ConfigMap : son nom, le fichier qui signale un dossier pour lui
   (`discover`), et la commande qui rend les manifestes (`generate`).
2. **Le conteneur annexe** ([`repo-server-patch.yaml`](../repo-server-patch.yaml)),
   ajouté au Deployment `argocd-repo-server` : une image qui contient
   l'outil (ici Helmfile et Helm), lancée par `argocd-cmp-server`.
3. **Le point de rencontre** : un socket Unix, dans le volume `plugins`
   partagé par les deux conteneurs. Le plugin y crée `helmfile.sock` ; le
   repo-server l'y trouve, par le nom du plugin.

```yaml
spec:
  template:
    spec:
      containers:
        - name: helmfile
          image: HELMFILE_IMAGE           # remplacé par versions.env
          command: [/var/run/argocd/argocd-cmp-server]
          env:                            # Helm écrit sous /tmp, pas /helm
            - {name: HOME, value: /tmp}
            - {name: HELM_CACHE_HOME, value: /tmp/helm/cache}
            - {name: HELM_CONFIG_HOME, value: /tmp/helm/config}
            - {name: HELM_DATA_HOME, value: /tmp/helm/data}
          securityContext:                # l'utilisateur d'Argo CD
            runAsNonRoot: true
            runAsUser: 999
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            capabilities: {drop: [ALL]}
          resources:
            requests: {cpu: 50m, memory: 128Mi}
            limits: {memory: 512Mi}
          volumeMounts:
            - {name: var-files, mountPath: /var/run/argocd}
            - {name: plugins, mountPath: /home/argocd/cmp-server/plugins}
            - name: cmp-helmfile
              mountPath: /home/argocd/cmp-server/config/plugin.yaml
              subPath: plugin.yaml
            - {name: cmp-tmp, mountPath: /tmp}
      volumes:
        - name: cmp-helmfile
          configMap: {name: argocd-cmp-helmfile}
        - name: cmp-tmp
          emptyDir: {}
```

Quatre détails font marcher l'ensemble :

- **`argocd-cmp-server` vient d'Argo CD**, pas de l'image : le conteneur
  d'initialisation `copyutil` du repo-server le copie dans le volume
  `var-files`. Toute image qui contient l'outil fait l'affaire, sans rien y
  ajouter.
- **L'utilisateur 999**, celui d'Argo CD : `argocd-cmp-server` le demande,
  et l'image officielle de Helmfile tourne sinon en `root`.
- **Un `/tmp` à soi** (`cmp-tmp`) : le patch met le système de fichiers de
  l'image en lecture seule, et Helm doit écrire son cache ; d'où `HOME` et
  `HELM_*_HOME` sous `/tmp`.
- **L'image figée par son empreinte** dans [`versions.env`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/versions.env) :
  un plugin exécute du code dans le repo-server, qui voit les identifiants
  de tous les dépôts. La documentation d'Argo CD le rappelle : n'installer
  que des plugins de source sûre.

Le livre écrit son plugin, sur l'image officielle de Helmfile, plutôt que
d'en prendre un tout fait (argocd-lovely-plugin, lucj/argocd-helmfile-plugin,
chatwork/argocd-helmfile…) : une ConfigMap de quinze lignes se relit en
entier, une image tierce non.

## L'installation

[`labo/argocd-helmfile.sh`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/labo/argocd-helmfile.sh)
applique la ConfigMap, ajoute le conteneur par un `kubectl patch` (fusion
stratégique : les conteneurs et volumes existants sont gardés), puis
redémarre le repo-server. Il se rejoue sans risque, et
`make labo-complet-plugin-helmfile` le lance.

> [!WARNING]
> Le labo installe Argo CD par ses manifestes, pas par une charte Helm : le
> patch est une modification à la main. Une réinstallation d'Argo CD (un
> nouveau `make labo-complet`) l'efface ; il faut relancer le script. Avec
> la charte Helm d'Argo CD, le conteneur se déclare dans ses valeurs
> (`repoServer.extraContainers`), et survit aux mises à jour.

## La démonstration

Le script [`demo.sh`](demo.sh) retire le plugin s'il est là, l'installe, et
regarde dans le conteneur. Sortie complète : [`resultats.txt`](resultats.txt).

**Le repo-server, avant** :

```text
== 1. Le repo-server, avant
  argocd-repo-server quay.io/argoproj/argocd:v3.6.2
```

**L'installation** :

```text
== 2. L'installation
$ labo/argocd-helmfile.sh installe
  plugin helmfile installé : helmfile argocd-repo-server
  helmfile ghcr.io/helmfile/helmfile:v1.8.3@sha256:4b48dff92783…
  argocd-repo-server quay.io/argoproj/argocd:v3.6.2
```

**Le conteneur helmfile** :

```text
== 3. Le conteneur helmfile
  utilisateur : uid=999(999) gid=0(root) groups=0(root)
  helmfile v1.8.3 ; helm v4.3.1+gc0d08d0
  $ cat /home/argocd/cmp-server/config/plugin.yaml
    apiVersion: argoproj.io/v1alpha1
    kind: ConfigManagementPlugin
    metadata:
      name: helmfile
    spec:
      discover:                   # un dossier avec ce fichier est pour moi
        fileName: helmfile.yaml.gotmpl
      generate:                   # les manifestes, sur la sortie standard
        command: [sh, -c]
        args:                     # ENVIRONNEMENT : donné par l'Application
          - >-
            helmfile --environment "${ARGOCD_ENV_ENVIRONNEMENT:-recette}"
            template --quiet --skip-tests --include-crds
  $ ls /home/argocd/cmp-server/plugins
    helmfile.sock
```

Le conteneur tourne en utilisateur 999, avec Helmfile 1.8.3 et Helm 4.3.1,
les versions du poste au chapitre V.2. La configuration est là où
`argocd-cmp-server` la cherche, et le socket porte le nom du plugin.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Retirer `runAsUser: 999` du patch et réinstaller. Que dit le journal du
   conteneur `helmfile` ?
3. Changer la commande du plugin dans [`plugin.yaml`](../plugin.yaml) et
   réappliquer la ConfigMap seule. Le plugin la voit-il sans redémarrage ?
