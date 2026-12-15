---
title: "B.3 Entrer, joindre, dépanner"
weight: 3
---

# B.3 Entrer, joindre, dépanner

| Pour… | Commande |
|---|---|
| lancer une commande dans un pod | `kubectl exec <pod> -- commande` |
| dans un Deployment (une copie) | `kubectl exec deploy/postgres -- psql …` |
| un shell | `kubectl exec -it <pod> -- sh` |
| copier un fichier | `kubectl cp <espace>/<pod>:/chemin fichier` (`tar` dans le pod) |
| joindre un Service depuis le poste | `kubectl port-forward svc/boutique 8080:80` |
| un pod sans shell | `kubectl debug <pod> --image=busybox --target=<conteneur> -it` |
| une copie du pod, pour essayer | `kubectl debug <pod> --copy-to=essai --image=…` |
| un nœud | `kubectl debug node/<nœud> -it --image=busybox` |
| un pod jetable | `kubectl run essai --rm -it --restart=Never --image=busybox -- sh` |
| les contextes | `kubectl config get-contexts`, `current-context` |
| changer de contexte | `kubectl config use-context <contexte>` |
| l'espace de noms par défaut | `kubectl config set-context --current --namespace=boutique` |
| un autre fichier kubeconfig | `KUBECONFIG=~/.kube/config-k8s-lab kubectl …` |
| ai-je le droit ? | `kubectl auth can-i delete pods -n boutique` |
| et lui ? | `kubectl auth can-i … --as=system:serviceaccount:<espace>:<compte>` |
| tous mes droits | `kubectl auth can-i --list -n boutique` |

## Dans le labo

Le script [`demo.sh`](demo.sh) lance ces commandes sur la boutique. Sortie
complète : [`resultats.txt`](resultats.txt).

```text
== 1. Entrer dans un pod
$ kubectl exec -n boutique client -- curl -s boutique/produits/1
{"id":1,"nom":"Moulin à café","prix_centimes":4990,"stock":3}
$ kubectl exec -n boutique deploy/postgres -- psql -U postgres -tAc \
    'select version()' | cut -c1-60
PostgreSQL 18.7 on x86_64-pc-linux-musl, compiled by gcc (Al
la boutique est distroless : pas de shell
$ kubectl exec -n boutique boutique-7b9f5768c5-fbcj8 -- sh -c true
executable file `sh` not found in $PATH: No such file or directory
command terminated with exit code 255
```

`exec deploy/postgres` choisit une copie du Deployment, sans avoir à
chercher son nom. La boutique, elle, est **distroless** : pas de shell,
`exec` n'a rien à lancer.

```text
== 2. Copier un fichier
$ kubectl cp boutique/client:/etc/resolv.conf resolv.conf && cat \
    resolv.conf
tar: removing leading '/' from member names
search boutique.svc.cluster.local svc.cluster.local cluster.local
nameserver 10.96.0.10
options ndots:5
```

`kubectl cp` passe par `tar` dans le pod ; une image sans `tar` (distroless)
ne se copie pas. Le fichier copié montre au passage le DNS d'un pod : les
domaines de recherche, et `ndots:5` (chapitre
[II.5](../../../fondations/services/)).

```text
== 3. Joindre un Service depuis le poste
$ kubectl port-forward -n boutique svc/boutique 18080:80 &
Forwarding from 127.0.0.1:18080 -> 8080
$ curl -s -o /dev/null -w '%{http_code}\n' localhost:18080/readyz
200
```

`port-forward` passe par le serveur d'API : rien n'est ouvert sur les
nœuds, et le tunnel tombe avec la commande. Pour essayer, pas pour servir.

```text
== 4. Dépanner : un conteneur éphémère, un pod jetable
$ kubectl debug -n boutique boutique-7b9f5768c5-fbcj8 \
    --image=docker.io/library/busybox:1.37 --target=boutique \
    --container=enquete --quiet -- ps
$ kubectl logs -n boutique boutique-7b9f5768c5-fbcj8 -c enquete
PID   USER     TIME  COMMAND
    1 65532     0:00 /boutique
   11 root      0:00 ps
$ kubectl run -n boutique jetable --rm -i --restart=Never --quiet \
    --image=docker.io/library/busybox:1.37 -- sh -c 'sleep 3; wget -qO- \
    boutique/produits/2'
{"id":2,"nom":"Théière en fonte","prix_centimes":3500,"stock":10}
```

Un **conteneur éphémère** s'ajoute au pod qui tourne, avec ses outils ;
`--target` lui fait voir les processus de la boutique (PID 1, sous
l'utilisateur 65532). Sans `-it`, il tourne seul, et on lit sa sortie par
`logs`. Le pod jetable, lui, appelle la boutique de l'intérieur du cluster,
puis disparaît (`--rm`). Chapitre [IV.2](../../../exploitation/debug/).

```text
== 5. Où suis-je, et qu'ai-je le droit de faire ?
$ kubectl config get-contexts -o name
kubernetes-admin@kubernetes
$ kubectl config current-context
kubernetes-admin@kubernetes
$ kubectl auth can-i delete pods -n boutique
yes
$ kubectl auth can-i delete pods -n boutique \
    --as=system:serviceaccount:boutique:default
no
```

Toujours savoir **sur quel cluster** on est avant une commande qui
modifie : le labo n'a qu'un contexte, un poste d'exploitation en a souvent
plusieurs. `auth can-i --as` vérifie les droits d'un autre, sans emprunter
son jeton (chapitre [IV.4](../../../exploitation/securite/)).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ouvrir un shell dans le pod `client` et appeler `postgres:5432` :
   qu'obtient-on, et pourquoi ?
3. Lister les droits du ServiceAccount `default` de l'espace `boutique`
   (`auth can-i --list --as=…`).
