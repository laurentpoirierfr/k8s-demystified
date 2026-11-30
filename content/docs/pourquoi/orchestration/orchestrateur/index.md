---
title: "I.3.2 Ce que fait un orchestrateur"
weight: 2
---

# I.3.2 Ce que fait un orchestrateur

## La boucle de réconciliation

Un orchestrateur ne reçoit pas des ordres (« lance une copie sur le
serveur 2 »). Il reçoit un **état voulu** (« il faut trois copies de la
boutique, en version 0.1.0 ») et le compare sans cesse à l'**état observé**.
Dès qu'ils diffèrent, il agit pour les rapprocher, puis recommence. Cette
boucle de réconciliation est le cœur de Kubernetes : chacun de ses
composants, appelés **contrôleurs**, en exécute une.

![La boucle de réconciliation : le contrôleur observe, compare l'état voulu de trois copies à l'état observé de deux, recrée la copie manquante, puis recommence](boucle.svg)

C'est ce qui le distingue d'un script : un script exécute une fois une suite
d'actions ; un contrôleur corrige un écart, en permanence, quelle qu'en soit la
cause. Le chapitre II.2 reviendra sur ce modèle, et sur l'image du thermostat.

## Six gestes dans le labo

Le script [`demo.sh`](demo.sh) les fait faire à Kubernetes, dans le labo
(`make labo` : trois nœuds, dont deux pour les applications). Il lance la
boutique depuis l'image publiée au [chapitre I.2](../../docker/registre/), et
sa base. Sortie complète : [`resultats.txt`](resultats.txt). Les commandes y
sont **impératives** (`kubectl create`, `scale`, `drain`) pour rester lisibles ;
le chapitre II.2 dira pourquoi on préfère décrire l'état voulu dans des
fichiers.

**1. Placer.** On demande trois copies ; le **planificateur** (*scheduler*)
choisit les nœuds.

```text
3 copies prêtes en 651 ms
POD                        NŒUD
boutique-5547456945-vhvj8  k8s-demystified-m02
boutique-5547456945-9trsf  k8s-demystified-m03
boutique-5547456945-rqmw5  k8s-demystified-m03
```

Aucune copie ne va sur le premier nœud, le control plane : la capitainerie ne
porte pas de conteneurs. Le temps compte une image déjà présente sur les
nœuds ; à la toute première exécution, ils doivent d'abord la télécharger.

**2. Remplacer.** On supprime une copie, comme si elle avait planté.

```text
supprimée : boutique-5547456945-9trsf
remplaçante créée en 90 ms : boutique-5547456945-htmcb
remplaçante prête en 566 ms

Qui l'a recréée ? (événements du contrôleur)
replicaset-controller   Created pod: boutique-5547456945-htmcb
```

Personne n'a demandé une nouvelle copie : le contrôleur des *ReplicaSets* a vu
qu'il en manquait une, et l'a créée en 90 ms. C'est exactement la boucle du
schéma.

**3. Ajuster.** On passe de trois à six copies.

```text
6 copies prêtes en 663 ms
k8s-demystified-m02 : 3 copie(s)   k8s-demystified-m03 : 3 copie(s)
```

**4. Vider un nœud** pour une maintenance (`kubectl drain`).

```text
PostgreSQL tourne sur : k8s-demystified-m03
$ kubectl drain k8s-demystified-m03 --ignore-daemonsets
  refusé : cannot delete Pods that declare no controller
  refusé : demo-orchestration/postgres
copies de la boutique déplacées et prêtes ailleurs en 7242 ms
k8s-demystified-m02 : 6 copie(s)
état du nœud : Ready,SchedulingDisabled
nœud remis en service ; les copies ne reviennent pas d'elles-mêmes :
k8s-demystified-m02 : 6 copie(s)
```

Le premier essai est **refusé** : la base a été lancée seule, sans contrôleur
pour la recréer ailleurs, et Kubernetes refuse de la détruire. C'est une leçon
en soi : un pod nu n'est pas protégé, et le chapitre III.2 donnera à
PostgreSQL un vrai contrôleur et un stockage qui survit au pod. Les copies de
la boutique, elles, sont recréées sur l'autre nœud. Les 7,2 secondes viennent
surtout de leur arrêt propre (les 5 s de `DELAI_ARRET`, [page I.2.2](../../docker/conteneur/)) ;
leurs remplaçantes, elles, démarrent tout de suite. Une fois le nœud remis en
service, rien ne revient : Kubernetes ne rééquilibre pas les copies qui
tournent.

**5. Joindre.** Un **Service** donne une adresse unique, `boutique:8080`, à
toutes les copies. Un pod client l'appelle 60 fois :

```text
essais refusés avant que le Service réponde : 3
puis 60 requêtes vers http://boutique:8080/, réparties ainsi :
  16  boutique-5547456945-k6qnt
  13  boutique-5547456945-wqsrg
  12  boutique-5547456945-vhvj8
   9  boutique-5547456945-nzhr8
   6  boutique-5547456945-rt9b2
   4  boutique-5547456945-4r4wv
  total : 60 réponses
```

Les six copies répondent, sans que le client connaisse aucune d'elles. La
répartition se fait au hasard, connexion par connexion, d'où les écarts sur
60 requêtes. Les premiers essais échouent : un Service tout juste créé met un
instant à être joignable depuis les nœuds. Le chapitre II.5 expliquera ce
qui se passe pendant cet instant.

**6. Mettre à jour, revenir en arrière.**

```text
nouvelle version déployée en 1941 ms
  révision 1
  révision 2
retour à la version précédente en 2305 ms
LOG_LEVEL dans le modèle de pod : (absent)
historique :  révision 2   révision 3
```

Toute modification du modèle de pod, ici une variable d'environnement, est
une nouvelle **révision** : Kubernetes remplace les copies par de nouvelles,
progressivement. `rollout undo` revient à la précédente, en créant une
révision 3 identique à la 1. Le chapitre II.4 détaillera ce remplacement
progressif.

> [!WARNING]
> `drain` est une panne **annoncée** : les copies partent tout de suite. Quand
> un nœud tombe sans prévenir, Kubernetes attend d'abord qu'il soit déclaré
> injoignable, puis, par défaut, encore 5 minutes avant de recréer ses pods
> ailleurs (tolérance `node.kubernetes.io/unreachable` de 300 s, visible dans
> chaque pod avec `kubectl describe pod`). D'où l'intérêt d'avoir toujours
> plusieurs copies, sur plusieurs nœuds.

## Exercice

1. Lancer `make labo`, puis [`demo.sh`](demo.sh), et comparer avec
   [`resultats.txt`](resultats.txt). Les noms des pods et les temps changeront.
2. Dans un second terminal, suivre les pods pendant la démonstration :
   `kubectl get pods -n demo-orchestration -w`. Quel état prend une copie
   supprimée avant de disparaître ?
3. Après la démonstration, recréer la boutique avec `kubectl create
   deployment` et `--replicas=0`. Combien de pods tournent ? Que fait le
   contrôleur ?

La [page suivante](../kubernetes/) dit d'où vient Kubernetes, ce qu'il coûte,
et quand s'en passer.
