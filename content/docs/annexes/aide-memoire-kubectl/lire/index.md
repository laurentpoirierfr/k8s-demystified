---
title: "B.1 Lire"
weight: 1
---

# B.1 Lire

| Pour… | Commande |
|---|---|
| lister | `kubectl get pods`, `get deploy,svc`, `get all` |
| tous les espaces de noms | `kubectl get pods -A` |
| plus de colonnes | `kubectl get pods -o wide` |
| par étiquette | `kubectl get pods -l app=boutique` |
| par champ | `kubectl get pods --field-selector status.phase!=Running` |
| ses colonnes | `-o custom-columns=NOM:.metadata.name,NŒUD:.spec.nodeName` |
| un champ | `-o jsonpath='{.spec.replicas}'` |
| l'objet entier | `-o yaml` |
| trier | `--sort-by=.status.containerStatuses[0].restartCount` |
| suivre les changements | `kubectl get pods -w` |
| le détail et les événements | `kubectl describe pod <pod>` |
| les journaux | `kubectl logs <pod>`, `logs deploy/boutique` |
| d'un conteneur précis | `kubectl logs <pod> -c <conteneur>` |
| du conteneur précédent (après un redémarrage) | `kubectl logs <pod> --previous` |
| de toutes les copies | `kubectl logs -l app=boutique --prefix` |
| en continu, récents | `kubectl logs -f --since=10m --tail=20` |
| les événements | `kubectl events`, `kubectl events --for pod/<pod>` |
| la consommation | `kubectl top pods`, `top nodes` |
| le sens d'un champ | `kubectl explain deploy.spec.strategy` |
| les types d'objets | `kubectl api-resources` |

## Dans le labo

Le script [`demo.sh`](demo.sh) lance ces commandes sur la boutique. Sortie
complète : [`resultats.txt`](resultats.txt).

```text
== 1. Ce qui tourne
$ kubectl get deploy,svc -n boutique
NAME                       READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/boutique   2/2     2            2           51s
deployment.apps/postgres   1/1     1            1           51s

NAME               TYPE        CLUSTER-IP     EXTERNAL-IP   PORT(S)    AGE
service/boutique   ClusterIP   10.111.107.1   <none>        80/TCP     51s
service/postgres   ClusterIP   10.107.37.13   <none>        5432/TCP   51s
$ kubectl get pods -n boutique -l app=boutique -o \
    custom-columns=NOM:.metadata.name,ÉTAT:.status.phase,NŒUD:.spec.nodeName
NOM                         ÉTAT      NŒUD
boutique-7b9f5768c5-58sp7   Running   node01
boutique-7b9f5768c5-w46sf   Running   controlplane
```

`deploy`, `svc` : les noms courts de l'[annexe A](../../glossaire/) ;
plusieurs types séparés par des virgules, en une seule commande.
`custom-columns` choisit ses colonnes, au lieu de découper `-o wide` avec
`awk`, qui se décale dès qu'une colonne contient une espace.

```text
== 2. Le détail d'un objet
$ kubectl describe deploy boutique -n boutique | sed -n \
    '/^Replicas/,/^Pod Template/p'
Replicas:               2 desired | 2 updated | 2 total | 2 available | 0
unavailable
StrategyType:           RollingUpdate
MinReadySeconds:        0
RollingUpdateStrategy:  25% max unavailable, 25% max surge
Pod Template:
$ kubectl get deploy boutique -n boutique -o \
    jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
ghcr.io/laurentpoirierfr/boutique:0.4.0
```

`describe` est fait pour être lu ; pour un script, on prend `jsonpath`, qui
donne la valeur seule.

```text
== 3. Les journaux
$ kubectl logs -l app=boutique -n boutique --prefix --tail=1 | grep -o \
    '^\[[^]]*\]\|"msg":"[^"]*"' | paste -d ' ' - -
[pod/boutique-7b9f5768c5-w46sf/boutique] "msg":"requête"
[pod/boutique-7b9f5768c5-58sp7/boutique] "msg":"prêt"
$ kubectl logs -l app=boutique -n boutique --since=5m | grep -c \
    '"code":200'
4
```

`logs -l` lit les journaux de toutes les copies, mais seulement les dix
dernières lignes de chacune par défaut (`--tail=-1` pour tout) ; en
continu (`-f`), il en suit cinq au plus (`--max-log-requests`). `--prefix`
dit de quelle copie vient chaque ligne.

```text
== 4. Les événements, la consommation
$ kubectl get events -n boutique --sort-by=.lastTimestamp -o \
    custom-columns=RAISON:.reason,OBJET:.involvedObject.name | tail -4
Unhealthy               postgres-7bf89944bd-rzgwp
Unhealthy               postgres-7bf89944bd-rzgwp
Unhealthy               boutique-7b9f5768c5-w46sf
Unhealthy               boutique-7b9f5768c5-58sp7
$ kubectl top pods -n boutique --sort-by=memory
NAME                        CPU(cores)   MEMORY(bytes)
postgres-7bf89944bd-rzgwp   25m          29Mi
boutique-7b9f5768c5-58sp7   1m           6Mi
boutique-7b9f5768c5-w46sf   1m           6Mi
client                      0m           0Mi
```

Les sondes ont échoué le temps que PostgreSQL démarre : les événements
`Unhealthy` le disent, et ne sont gardés qu'une heure. `top` lit
metrics-server, qui ne connaît un pod qu'une minute environ après son
démarrage.

```text
== 5. La documentation, sans quitter le terminal
$ kubectl explain deploy.spec.replicas | grep -v '^$'
GROUP:      apps
KIND:       Deployment
VERSION:    v1
FIELD: replicas <integer>
DESCRIPTION:
    Number of desired pods. This is a pointer to distinguish between explicit
    zero and not specified. Defaults to 1.
```

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Lister, dans tout le cluster, les pods qui ne sont pas `Running`, avec
   leur espace de noms et leur nœud.
3. Afficher l'image de chaque conteneur de chaque pod de `kube-system`, en
   une commande.
