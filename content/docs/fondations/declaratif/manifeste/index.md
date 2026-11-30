---
title: "II.2.2 Anatomie d'un manifeste"
weight: 2
---

# II.2.2 Anatomie d'un manifeste

## Le manifeste de la boutique

Le fichier [`boutique.yaml`](boutique.yaml) contient cinq objets, séparés par
`---` : l'espace de noms `boutique`, puis, pour la base et pour l'API, un
Deployment et un Service. Voici le Deployment de l'API :

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: boutique
  namespace: boutique
  labels:
    app: boutique
spec:
  replicas: 2
  selector:
    matchLabels:
      app: boutique
  template:
    metadata:
      labels:
        app: boutique
    spec:
      containers:
        - name: boutique
          image: ghcr.io/laurentpoirierfr/boutique:0.1.0
          env:
            - name: PGHOST
              value: postgres
            # … PGUSER, PGPASSWORD, PGDATABASE
          ports:
            - name: http
              containerPort: 8080
```

Tout manifeste a la même forme, quelle que soit la ressource :

![Anatomie du manifeste : apiVersion et kind disent quoi, metadata qui, spec ce qu'on veut, écrit par vous ; status ce qui est, écrit par Kubernetes](anatomie.svg)

| Bloc | Rôle | Écrit par |
|---|---|---|
| `apiVersion`, `kind` | **quoi** : le type de ressource (`Deployment`) et la version de son API (`apps/v1`) | vous |
| `metadata` | **qui** : nom, espace de noms, étiquettes (*labels*) ; le couple nom et espace de noms est unique | vous, puis Kubernetes ajoute les siens (`uid`, `generation`…) |
| `spec` | **ce qu'on veut** : l'état voulu, propre à chaque type de ressource | vous |
| `status` | **ce qui est** : l'état observé | Kubernetes, jamais vous |

La `spec` d'un Deployment contient elle-même un **modèle de pod**
(`template`) : les pods que le Deployment fera créer en `replicas`
exemplaires. Le chapitre II.3 détaillera ce que contient un pod, et le
chapitre II.4 ce que fait un Deployment.

> [!WARNING]
> Ce premier manifeste a trois défauts assumés, que la partie III corrige : le
> mot de passe de la base est en clair (chapitre III.1), les données de
> PostgreSQL disparaissent si son pod est recréé (III.2), et rien ne dit à
> Kubernetes si l'API est en bonne santé (III.4). Il ne sert qu'à montrer la
> forme d'un manifeste.

## La démonstration

Le script [`demo.sh`](demo.sh) applique ce manifeste, et observe ce que
Kubernetes en fait. Sortie complète : [`resultats.txt`](resultats.txt).

**Le serveur d'API documente chaque champ** :

```text
$ kubectl explain deployment.spec.replicas
  GROUP:      apps
  KIND:       Deployment
  VERSION:    v1
  FIELD: replicas <integer>
  DESCRIPTION:
      Number of desired pods. This is a pointer to distinguish between explicit
```

`kubectl explain` interroge le serveur d'API : la documentation vient du
cluster lui-même, à sa version exacte. `kubectl explain deployment.spec
--recursive` affiche tous les champs d'un coup.

**spec et status** :

```text
juste après apply :
  spec.replicas=2  generation=1  observedGeneration=1  readyReplicas=(absent)
une fois les copies prêtes :
  spec.replicas=2  generation=1  observedGeneration=1  readyReplicas=2
après apply d'un fichier à 3 copies :
  spec.replicas=3  generation=2  observedGeneration=2  readyReplicas=2
une fois les 3 copies prêtes :
  spec.replicas=3  generation=2  observedGeneration=2  readyReplicas=3

les conditions écrites par le contrôleur :
  Progressing=True  (NewReplicaSetAvailable)
  Available=True  (MinimumReplicasAvailable)
```

Chaque modification de la `spec` incrémente `metadata.generation`. Le
contrôleur, quand il l'a prise en compte, recopie ce numéro dans
`status.observedGeneration` : les deux égaux, la consigne a été lue. Il reste
alors à l'atteindre, ce que dit `readyReplicas` : d'abord absent, puis 2 ; après
le passage à 3 copies, encore 2, puis 3. Le contrôleur du labo est si rapide
que la génération observée rattrape la demandée avant la première lecture.
Les **conditions** résument l'état pour un humain : le déploiement progresse,
et assez de copies sont disponibles.

**Les étiquettes relient les objets** :

```text
sélecteur du Deployment : app=boutique
POD                         ÉTIQUETTES
boutique-68fd9f94dc-bds8p   app:boutique pod-template-hash:68fd9f94dc
boutique-68fd9f94dc-h6qcl   app:boutique pod-template-hash:68fd9f94dc
boutique-68fd9f94dc-wk8x9   app:boutique pod-template-hash:68fd9f94dc
```

Un Deployment ne garde pas la liste de ses pods : il les **sélectionne** par
leurs étiquettes. Ses pods portent `app: boutique`, recopiée du modèle, et une
étiquette `pod-template-hash` ajoutée par Kubernetes pour distinguer les
versions du modèle (chapitre II.4). Le Service `boutique` trouve ses copies de
la même façon (chapitre II.5).

**Un champ mal orthographié est refusé** :

```text
$ kubectl apply -f faute.yaml   (replica au lieu de replicas)
  refusé : unknown field "spec.replica"
```

Le serveur d'API valide le manifeste avant de l'enregistrer : une faute de
frappe ne passe pas en silence.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Après `kubectl apply -f boutique.yaml`, comparer le fichier avec
   `kubectl -n boutique get deployment boutique -o yaml`. Quels champs
   Kubernetes a-t-il ajoutés à `metadata` et à `spec` ?
3. Modifier l'étiquette du modèle de pod (`app: boutique` → `app: autre`)
   sans toucher au sélecteur, puis appliquer. Que répond le serveur d'API, et
   pourquoi ?

La [page suivante](../ecart/) montre comment Kubernetes corrige l'écart entre
la consigne et la réalité.
