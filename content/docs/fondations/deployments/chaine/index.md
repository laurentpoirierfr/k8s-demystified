---
title: "II.4.1 Deployment, ReplicaSet, pods"
weight: 1
---

# II.4.1 Deployment, ReplicaSet, pods

## Trois niveaux

Un Deployment ne crée pas lui-même ses pods. Il passe par un objet
intermédiaire, le **ReplicaSet**, dont le seul travail est de maintenir un
nombre de copies d'un modèle de pod : c'est la boucle du
[chapitre I.3](../../../pourquoi/orchestration/orchestrateur/). Le Deployment,
lui, gère des ReplicaSets : **un par version du modèle de pod**. Mettre à jour,
c'est faire grandir le ReplicaSet de la nouvelle version et rétrécir celui de
l'ancienne.

![Le Deployment gère un ReplicaSet par version du modèle de pod ; chaque ReplicaSet gère ses pods ; l'ancien ReplicaSet reste à zéro copie pour revenir en arrière](chaine.svg)

Le manifeste du chapitre, [`boutique.yaml`](../mise-a-jour/boutique.yaml),
décrit quatre copies de la boutique et la façon de les mettre à jour :

```yaml
spec:
  replicas: 4
  revisionHistoryLimit: 5         # versions gardées pour revenir en arrière
  progressDeadlineSeconds: 60     # au-delà, la mise à jour est déclarée bloquée
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1                 # au plus 1 copie de plus que demandé
      maxUnavailable: 0           # jamais moins de copies prêtes que demandé
  template:
    # … le modèle de pod, avec une sonde de disponibilité
```

## La démonstration

Le script [`demo.sh`](demo.sh) applique ce manifeste dans le labo léger, puis
remonte la chaîne et la bouscule. Sortie complète : [`resultats.txt`](resultats.txt).

**Qui possède qui** :

```text
pod boutique-69d65bdf67-58cdp
  appartient à ReplicaSet boutique-69d65bdf67
  qui appartient à Deployment/boutique
étiquette ajoutée aux pods : pod-template-hash=69d65bdf67
```

Chaque objet désigne son propriétaire (`metadata.ownerReferences`). Le nom du
ReplicaSet, et l'étiquette `pod-template-hash` de ses pods, viennent d'une
empreinte du modèle de pod : deux versions du modèle donnent deux ReplicaSets
distincts, qui ne se marchent pas dessus.

**Passer à l'échelle** :

```text
8 copies en 1562 ms ; ReplicaSets :
  boutique-69d65bdf67   8     8
2 copies en 137 ms ; ReplicaSets :
  boutique-69d65bdf67   2     2
```

Changer le nombre de copies ne change pas le modèle de pod : c'est le même
ReplicaSet qui grandit ou rétrécit, et aucune « version » n'est créée.
Monter prend le temps de démarrer des pods ; descendre est quasi immédiat,
les pods en trop recevant simplement leur `SIGTERM`.

**Supprimer un maillon** :

```text
recréé, même nom, nouvel uid ; 2 copies prêtes en 1857 ms
  boutique-69d65bdf67   2     2
```

Le ReplicaSet supprimé emporte ses pods (ils lui appartenaient). Mais le
Deployment, lui, existe toujours, voit qu'il lui manque le ReplicaSet de sa
version courante, et le recrée : même modèle, donc même nom, avec un nouvel
identifiant. Supprimer un maillon ne sert à rien : le niveau du dessus le
recrée. C'est le Deployment qu'on supprime, ou qu'on modifie.

> [!TIP]
> On ne touche jamais à un ReplicaSet à la main : on modifie le Deployment, et
> il fait le reste. `kubectl get rs` sert à observer, notamment pendant une
> mise à jour, quand deux ReplicaSets coexistent.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Après `kubectl apply -f boutique.yaml`, changer seulement une étiquette du
   **Deployment** (pas du modèle de pod), puis `kubectl get rs`. Un nouveau
   ReplicaSet apparaît-il ? Et si l'on change une variable d'environnement du
   modèle ?
3. Supprimer le Deployment avec `kubectl delete deployment boutique
   --cascade=orphan`. Que deviennent le ReplicaSet et les pods ?

La [page suivante](../mise-a-jour/) met à jour la boutique sous trafic.
