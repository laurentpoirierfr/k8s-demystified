---
title: "II.3.2 La vie d'un pod"
weight: 2
---

# II.3.2 La vie d'un pod

## Du démarrage à la fin

Un pod passe par des **phases**, que `kubectl get pods` affiche dans sa
colonne `STATUS` :

| Phase | Ce qu'elle veut dire |
|---|---|
| `Pending` | accepté, mais pas encore en marche : en attente d'un nœud, d'une image, ou de ses conteneurs d'initialisation |
| `Running` | placé sur un nœud, au moins un conteneur en marche |
| `Succeeded` | tous les conteneurs se sont terminés avec succès, et ne redémarreront pas (`Completed`) |
| `Failed` | tous les conteneurs se sont terminés, au moins un en échec, et ne redémarreront pas |

La colonne `STATUS` affiche souvent plus précis que la phase : `Init:0/1`
(conteneurs d'initialisation en cours), `Error`, `Completed`. Chaque conteneur
a en outre son propre état : `waiting`, `running` ou `terminated`.

## Les conteneurs d'initialisation

Un pod peut déclarer des **conteneurs d'initialisation** (`initContainers`).
Ils s'exécutent **un par un, jusqu'au bout**, avant que les conteneurs
principaux ne démarrent. S'ils échouent, Kubernetes les relance ; tant qu'ils
n'ont pas réussi, l'application ne démarre pas. Ils servent à préparer le
terrain : attendre une dépendance, appliquer une migration, télécharger une
configuration.

Le pod [`boutique-init.yaml`](boutique-init.yaml) attend que la base réponde :

```yaml
spec:
  initContainers:
    - name: attend-postgres
      image: docker.io/library/postgres:18-alpine   # pour pg_isready
      command: ["sh", "-c"]
      args:
        - |
          until pg_isready -h postgres -q; do
            echo "base pas encore prête"; sleep 2
          done
          echo "base prête"
  containers:
    - name: boutique
      # … comme avant
```

## La démonstration

Le script [`demo.sh`](demo.sh) lance ce pod **avant** la base, puis un
conteneur qui échoue sans cesse, puis les trois politiques de redémarrage.
Sortie complète : [`resultats.txt`](resultats.txt). Il dure environ 4 minutes.

**1. Le conteneur d'initialisation attend la base** :

```text
    0 s  Init:0/1
   16 s  (on lance enfin la base)
   23 s  Running
journal du conteneur d'initialisation :
  base pas encore prête (x3)
  base prête (x1)
```

Pendant 16 s, il n'y a pas de base : le pod reste en `Init:0/1`, et la
boutique n'est même pas lancée. La base créée, il lui faut quelques secondes
pour répondre ; le conteneur d'initialisation le voit, se termine, et la
boutique démarre à 23 s. Son journal, toujours lisible avec `kubectl logs
boutique-init -c attend-postgres`, raconte l'attente. (Trois messages en 16 s,
et non huit : tant que le Service `postgres` n'existe pas, chaque essai de
`pg_isready` met 5 s à abandonner, mesurés à part, plus les 2 s de pause.)

![La vie d'un pod : Pending, conteneur d'initialisation jusqu'à la base, Running ; puis un conteneur en échec relancé après des attentes qui doublent](cycle.svg)

**2. Un conteneur qui échoue sans cesse** (`sleep 1; exit 1`, en
`restartPolicy: Always`) :

```text
    4 s  redémarrage n° 1  (4 s après le précédent)
   15 s  redémarrage n° 2  (11 s après le précédent)
   46 s  redémarrage n° 3  (31 s après le précédent)
  103 s  redémarrage n° 4  (57 s après le précédent)
  après 150 s : statut Error, 4 redémarrages
  état du conteneur pendant l attente : terminated
  événement BackOff (x4) : Back-off restarting failed container echoue in pod
```

Kubernetes relance le conteneur, mais pas tout de suite : il attend de plus en
plus longtemps entre deux essais, pour ne pas épuiser le nœud ni la base que
l'application appellerait en boucle. Le délai double à chaque échec (10, 20,
40 s…, à quoi s'ajoute la seconde d'exécution), jusqu'à un plafond de
5 minutes ; il repart de zéro quand le conteneur a tenu 10 minutes. Un autre
passage du script a mesuré 12, 28 et 45 s : l'ordre de grandeur est stable,
pas la seconde près.

> [!NOTE]
> On parle souvent de `CrashLoopBackOff`, le motif d'attente qu'affichaient
> les versions précédentes de Kubernetes pendant ces délais. Dans le labo
> (Kubernetes 1.37), le conteneur reste `terminated` pendant l'attente, et la
> colonne `STATUS` affiche `Error`. L'attente se lit dans les événements :
> `BackOff`, « Back-off restarting failed container ». Le chapitre IV.2
> apprendra à diagnostiquer ces pods.

**3. Les trois politiques de redémarrage** (`restartPolicy`), sur un conteneur
qui sort avec le code 0 (succès) ou 1 (échec), 30 s après son lancement :

```text
  politique   sortie statut             redémarrages
  Always      0      Completed          2
  Always      1      Error              2
  OnFailure   0      Completed          0
  OnFailure   1      Error              2
  Never       0      Completed          0
  Never       1      Error              0
```

| `restartPolicy` | Relance après un échec | Relance après un succès | Pour |
|---|---|---|---|
| `Always` (défaut) | oui | **oui** | un service qui doit tourner en permanence |
| `OnFailure` | oui | non | une tâche à mener à bien, quitte à réessayer |
| `Never` | non | non | une tâche à ne jamais rejouer |

La ligne qui surprend est la première : en `Always`, un conteneur qui **a
réussi** est relancé quand même, puisqu'un service n'est pas censé s'arrêter.
Une tâche qui doit se terminer ne se met donc jamais dans un pod `Always`,
donc jamais dans un Deployment : c'est le rôle d'un Job (page suivante).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
   Les intervalles de l'étape 2 varieront de quelques secondes.
2. Ajouter à `boutique-init.yaml` un second conteneur d'initialisation qui
   échoue (`exit 1`). Que devient la colonne `STATUS` ? Le premier est-il
   rejoué ?
3. Suivre un pod en échec avec `kubectl get pod echoue -w` et
   `kubectl describe pod echoue` : où lit-on le code de sortie, et l'heure du
   prochain essai ?

La [page suivante](../a-la-main/) explique pourquoi on ne crée presque jamais
ces pods soi-même.
