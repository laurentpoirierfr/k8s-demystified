---
title: "B.2 Agir"
weight: 2
---

# B.2 Agir

| Pour… | Commande |
|---|---|
| voir ce qui changerait | `kubectl diff -f boutique.yaml` |
| appliquer un fichier, un dossier | `kubectl apply -f boutique.yaml`, `apply -f dossier/` |
| une recette Kustomize | `kubectl apply -k overlays/recette` |
| appliquer côté serveur | `kubectl apply --server-side -f boutique.yaml` |
| créer sans fichier | `kubectl create deployment`, `create configmap --from-file` |
| un manifeste de départ | `kubectl create deployment x --image=y --dry-run=client -o yaml` |
| changer le nombre de copies | `kubectl scale deploy/boutique --replicas=3` |
| changer l'image | `kubectl set image deploy/boutique boutique=…:0.5.0` |
| une variable d'environnement | `kubectl set env deploy/boutique CLE=valeur` |
| une étiquette, une annotation | `kubectl label …`, `kubectl annotate …` |
| un champ | `kubectl patch deploy/boutique -p '{"spec":…}'` |
| modifier dans l'éditeur | `kubectl edit deploy/boutique` |
| suivre une mise à jour | `kubectl rollout status deploy/boutique` |
| l'historique, revenir en arrière | `kubectl rollout history`, `rollout undo` |
| relancer toutes les copies | `kubectl rollout restart deploy/boutique` |
| supprimer | `kubectl delete -f boutique.yaml`, `delete pod <pod>` |
| attendre une condition | `kubectl wait --for=condition=Available deploy/boutique` |

## Dans le labo

Le script [`demo.sh`](demo.sh) lance ces commandes sur la boutique. Sortie
complète : [`resultats.txt`](resultats.txt).

```text
== 1. Voir avant d'appliquer
$ kubectl diff -f boutique-3.yaml | grep '^[-+] '
-  generation: 1
+  generation: 2
-  replicas: 2
+  replicas: 3
$ kubectl apply -f boutique-3.yaml
namespace/boutique unchanged
secret/postgres configured
deployment.apps/boutique configured
service/boutique unchanged
pod/client unchanged
$ kubectl rollout status deploy/boutique -n boutique | tail -1
deployment "boutique" successfully rolled out
```

`diff` dit ce qu'`apply` va changer, avant de le faire ; il sort avec le
code 1 quand il y a une différence, ce qui sert dans un script.

```text
== 2. Changer une valeur, sans fichier
$ kubectl scale deploy/boutique -n boutique --replicas=2
deployment.apps/boutique scaled
$ kubectl set env deploy/boutique -n boutique NIVEAU_JOURNAL=debug
deployment.apps/boutique env updated
$ kubectl label deploy/boutique -n boutique equipe=vitrine
deployment.apps/boutique labeled
$ kubectl annotate deploy/boutique -n boutique \
    kubernetes.io/change-cause='journal détaillé'
deployment.apps/boutique annotated
$ kubectl patch deploy/boutique -n boutique -p \
    '{"spec":{"revisionHistoryLimit":5}}'
deployment.apps/boutique patched
```

Chacune de ces commandes est **impérative** : le cluster change, mais pas
le fichier. Au prochain `apply`, le fichier gagne, et le nombre de copies
revient à ce qu'il dit (chapitre [II.2](../../../fondations/declaratif/)).
Utile pour intervenir vite, à reporter ensuite dans git.

```text
== 3. Déployer, revenir en arrière
$ kubectl rollout history deploy/boutique -n boutique
deployment.apps/boutique
REVISION  CHANGE-CAUSE
1         <none>
2         journal détaillé

$ kubectl rollout undo deploy/boutique -n boutique
Warning: resource deployments/boutique was previously managed with 'kubectl
apply'. Rolling back will not update the
kubectl.kubernetes.io/last-applied-configuration annotation, which may cause
unexpected behavior on future 'kubectl apply' operations. Consider using
$ kubectl rollout status deploy/boutique -n boutique | tail -1
deployment "boutique" successfully rolled out
$ kubectl rollout restart deploy/boutique -n boutique
deployment.apps/boutique restarted
$ kubectl rollout status deploy/boutique -n boutique | tail -1
deployment "boutique" successfully rolled out
```

Seuls les changements du gabarit des pods (`set env`, `set image`)
créent une révision ; `scale`, `label` ou `patch` de
`revisionHistoryLimit` n'en créent pas. L'annotation
`kubernetes.io/change-cause` remplit la colonne `CHANGE-CAUSE`.
L'avertissement de `rollout undo` est à prendre au sérieux : le fichier et
le cluster ne disent plus la même chose ; en GitOps, on revient en arrière
par un `git revert`, pas par `rollout undo`.

```text
== 4. Supprimer
$ kubectl delete pod boutique-5c985c6597-7sb55 -n boutique
pod "boutique-5c985c6597-7sb55" deleted from boutique namespace
$ kubectl get pods -n boutique -l app=boutique -o \
    custom-columns=NOM:.metadata.name,ÉTAT:.status.phase
NOM                         ÉTAT
boutique-5c985c6597-pw29d   Running
boutique-5c985c6597-qdt55   Running
  le pod supprimé est remplacé par le ReplicaSet, sous un autre nom
```

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Après `rollout undo`, relancer `kubectl diff -f boutique-3.yaml` :
   qu'annonce-t-il ?
3. Générer avec `--dry-run=client -o yaml` le manifeste d'un Deployment
   `vitrine`, puis l'appliquer.
