---
title: "I.2.2 Le conteneur : lancer, observer, arrêter"
weight: 2
---

# I.2.2 Le conteneur : lancer, observer, arrêter

## Lancer la boutique et sa base

Une image ne fait rien : c'est un modèle. Un **conteneur** est une instance
lancée à partir d'elle, comme un processus est une instance d'un programme.
On peut lancer dix conteneurs depuis la même image.

La boutique a besoin de PostgreSQL. On crée un **réseau** pour les deux
conteneurs, puis on les lance dedans :

```bash
podman network create boutique
podman run -d --name db --network boutique \
    -e POSTGRES_PASSWORD=demo docker.io/library/postgres:18-alpine
podman run -d --name boutique --network boutique -p 8080:8080 \
    -e PGHOST=db -e PGUSER=postgres -e PGPASSWORD=demo \
    localhost/boutique:dev
```

| Option | Ce qu'elle fait |
|---|---|
| `-d` | détache le conteneur : il tourne en arrière-plan |
| `--name db` | lui donne un nom, à la place d'un nom tiré au hasard |
| `--network boutique` | le place sur un réseau où **les conteneurs se trouvent par leur nom** : la boutique joint la base à l'adresse `db` |
| `-p 8080:8080` | publie un port : le port 8080 du poste mène au port 8080 du conteneur |
| `-e PGHOST=db` | passe une variable d'environnement : c'est ainsi qu'on configure la boutique |

La base n'a pas de `-p` : seule la boutique a besoin de la joindre, par le
réseau interne. Ne publier que ce qui doit être joint de l'extérieur.

## La démonstration

Le script [`demo.sh`](demo.sh) lance la base et la boutique, les observe,
puis les arrête de deux façons. Sortie complète :
[`resultats.txt`](resultats.txt).

```text
GET  /          {"pod":"4e5b45bc3ff6","service":"boutique","version":"dev"}
POST /commandes {"id":1,"produit_id":2,"quantite":1,"total_centimes":3500}
```

Le champ `pod` contient le nom de machine du conteneur : par défaut, son
identifiant court. Dans Kubernetes, ce sera le nom du pod.

**Observer.** Le moteur sait quels conteneurs tournent, et garde ce qu'ils
écrivent sur leur sortie standard (le script retire de chaque ligne les champs
`time` et `level`, pour la largeur de la page) :

```text
d-boutique	en marche	0.0.0.0:18091->8080/tcp
d-db	en marche	5432/tcp

{"msg":"démarrage","version":"dev","pod":"4e5b45bc3ff6","adresse":":8080"}
{"msg":"prêt"}
{"msg":"requête","methode":"POST","chemin":"/commandes","code":201,"duree_ms":6}
```

La boutique n'écrit aucun fichier de journal : elle écrit sur sa sortie
standard, et `podman logs` la relit. C'est la règle pour une application en
conteneur, et c'est ce que Kubernetes collectera au chapitre IV.3.

**Entrer dans un conteneur.** `exec` lance une commande de plus dans un
conteneur qui tourne. Encore faut-il qu'elle existe :

```text
$ podman exec d-boutique sh
crun: executable file `sh` not found in $PATH
$ podman exec d-db psql -U postgres -tAc 'SELECT count(*) FROM commande'
1
```

L'image de la boutique n'a pas de shell : c'est voulu
([page I.2.1](../image/)). On l'observe de l'extérieur, par ses journaux, ses
sondes et ses métriques. L'image de PostgreSQL, elle, contient `psql`, et on
y voit la commande que la boutique vient d'écrire.

## Les états d'un conteneur

![Cycle de vie d'un conteneur : create le crée, start le démarre, stop envoie SIGTERM puis SIGKILL après le délai de grâce, kill envoie SIGKILL tout de suite, rm le supprime ; un conteneur arrêté peut redémarrer](cycle.svg)

```text
create  → created
start   → running
stop    → exited   (code de sortie 137)
start   → running   (le même conteneur repart)
rm      → (n'existe plus)
```

`run` enchaîne `create` et `start`. Un conteneur arrêté existe toujours, avec
sa couche d'écriture et ses journaux : `start` le relance tel quel. Seul `rm`
le supprime, et avec lui tout ce qu'il avait écrit hors d'un volume.

Le code 137 vient de `stop -t 0` : un délai de grâce nul, donc un `SIGKILL`
immédiat (128 + 9, comme au [chapitre I.1](../../serveurs-conteneurs/conteneurs/)).

## Arrêter proprement ou tuer

`stop` n'arrête pas brutalement : il envoie d'abord le signal `SIGTERM`, qui
demande au programme de s'arrêter, et n'envoie `SIGKILL` qu'après un délai de
grâce (10 secondes par défaut). `kill` envoie `SIGKILL` tout de suite. La
boutique, elle, a été écrite pour bien réagir à `SIGTERM` : elle se déclare
« pas prête », sert encore pendant `DELAI_ARRET` (5 s), termine les requêtes
en cours, puis sort.

```text
stop : 5144 ms, code de sortie 0
  journal : "msg":"arrêt demandé","delai_arret":"5s"
  journal : "msg":"arrêt terminé"
kill : 122 ms, code de sortie 137
  journal : rien, le processus n'a pas eu le temps de s'arrêter
```

Avec `stop`, la boutique a pris ses 5 secondes et s'est arrêtée d'elle-même,
code 0. Avec `kill`, elle est morte en 122 ms, au milieu de ce qu'elle
faisait, sans un mot dans son journal.

> [!WARNING]
> Un programme qui ignore `SIGTERM` est tué au bout du délai de grâce, à
> chaque arrêt et donc à chaque mise à jour. Kubernetes arrête les pods
> exactement de cette façon (chapitre II.4) : une application qui ne gère pas
> `SIGTERM` coupe des requêtes à chaque déploiement.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Lancer la base et la boutique à la main avec les commandes ci-dessus, puis
   `curl localhost:8080/produits`. Que répond `/readyz` si l'on arrête la base
   (`podman stop db`) ? Et `/healthz` ?
3. Relancer la boutique avec `-e DELAI_ARRET=0`, puis chronométrer
   `time podman stop boutique`.
4. Nettoyer : `podman rm -f boutique db && podman network rm boutique`.

La [page suivante](../registre/) publie l'image pour que d'autres machines
puissent la lancer.
