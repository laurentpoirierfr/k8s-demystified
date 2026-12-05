---
title: "II.5.3 De l'adresse du Service au pod"
weight: 3
---

# II.5.3 De l'adresse du Service au pod

## Personne au milieu

L'adresse d'un Service n'appartient à aucune machine : aucun programme
n'écoute sur `10.101.156.28`. Elle n'existe que dans des **règles réseau**,
posées sur chaque nœud par **kube-proxy** (un pod par nœud,
[chapitre II.1](../../architecture/)). kube-proxy suit les listes des Services
(les EndpointSlices de la [page II.5.1](../adresse/)) et les traduit en
règles du noyau : un paquet adressé au Service voit son adresse de
destination remplacée par celle d'un pod, sur le nœud même d'où il part. Il
n'y a pas de répartiteur central, donc pas de goulet ni de point de panne
unique.

![Sur chaque nœud, kube-proxy suit la liste du Service et la traduit en règles iptables ; l'adresse du Service est redirigée au hasard vers l'un des pods](kube-proxy.svg)

Le labo léger utilise le mode `iptables` de kube-proxy, le plus répandu ;
kube-proxy sait aussi écrire ses règles avec `nftables` ou `ipvs`, sans rien
changer au principe.

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique en trois copies, lit les
règles d'un nœud, mesure leur délai quand un pod s'arrête, puis essaie les
autres types de Service. Sortie complète : [`resultats.txt`](resultats.txt).
Il dure environ 3 minutes.

**Les règles d'un nœud** :

```text
adresse du Service : 10.101.156.28:8080
  vers 10.244.1.49:8080 : probabilité 0.33
  vers 10.244.1.50:8080 : probabilité 0.50
  vers 10.244.2.99:8080 : tout le reste
```

Trois règles, essayées dans l'ordre. La première prend une connexion sur
trois ; la deuxième, une sur deux de celles qui restent ; la dernière, tout le
reste. Chaque pod reçoit donc un tiers des connexions. Le tirage se fait à
**chaque nouvelle connexion**, pas à chaque requête : un client qui garde sa
connexion ouverte (HTTP *keep-alive*, gRPC) parle toujours au même pod.

**La répartition de 300 appels** (300 connexions, une par appel) :

```text
  92 boutique-5b98fd9cf7-gkt9r
  101 boutique-5b98fd9cf7-hd7vq
  107 boutique-5b98fd9cf7-jczlf
```

Au hasard, et donc pas exactement 100 chacun ; mais aucun pod n'est oublié.

**Un pod s'arrête** : pour chaque nœud, une boucle relève toutes les 50 ms si
ses règles désignent encore le pod ; une autre suit la liste du Service. On
supprime le pod, et l'on note quand chacune l'oublie, en millisecondes après
la suppression.

```text
nœuds : k8s-demystified k8s-demystified-m02 k8s-demystified-m03
essai 1 : liste +79 ms ; règles des nœuds +129 +127 +127 ms
essai 2 : liste +67 ms ; règles des nœuds +89 +89 +89 ms
essai 3 : liste +64 ms ; règles des nœuds +84 +84 +84 ms
essai 4 : liste +72 ms ; règles des nœuds +114 +109 +109 ms
essai 5 : liste +58 ms ; règles des nœuds +83 +83 +83 ms
```

Le pod qui s'arrête sort de la liste en 60 à 80 ms, et des règles des trois
nœuds 20 à 50 ms plus tard. C'est la course du
[chapitre II.4](../../deployments/mise-a-jour/), mesurée : pendant ce dixième
de seconde, des connexions peuvent encore partir vers un pod qui s'arrête. Un
pod qui s'arrête net les refuse ; un pod qui continue de servir pendant son
arrêt propre (5 s pour la boutique) les sert. Dans un petit labo au repos,
c'est rapide ; sur un gros cluster, avec des milliers de Services, chaque
nœud a plus de règles à réécrire et le délai s'allonge, d'où l'intérêt d'une
marge.

**Les autres types de Service** :

```text
NodePort : le port 31387 est ouvert sur chaque nœud ; 3 appels par nœud
  k8s-demystified      0 copie(s) ; 192.168.67.2:31387 -> rzdjv rzdjv qj9ps
  k8s-demystified-m02  2 copie(s) ; 192.168.67.3:31387 -> rzdjv qj9ps xz6sm
  k8s-demystified-m03  1 copie(s) ; 192.168.67.4:31387 -> xz6sm qj9ps rzdjv
LoadBalancer, 20 s après sa création :
  boutique-lb   LoadBalancer   (en attente)
```

Les types s'emboîtent :

| Type | Ce qu'il ajoute | Joignable depuis |
|---|---|---|
| `ClusterIP` | une adresse interne | l'intérieur du cluster |
| `NodePort` | un port (30000 à 32767) ouvert sur **chaque** nœud | tout ce qui joint un nœud |
| `LoadBalancer` | une adresse externe, fournie par l'infrastructure | l'extérieur |

Le NodePort répond sur les trois nœuds, même sur celui qui n'a aucune copie de
la boutique : ses règles renvoient la connexion vers un pod d'un autre nœud.
Le LoadBalancer, lui, reste **en attente** : Kubernetes ne sait pas fabriquer
d'adresse externe, il la demande à l'infrastructure. Un cloud en fournit une
(un répartiteur de charge du fournisseur) ; dans un cluster sur ses propres
machines, il faut un composant comme **MetalLB**, celui du
[labo complet](../../../annexes/labo-local/k8s-provisioner/). Avec minikube,
`minikube tunnel` joue ce rôle le temps de l'essai.

> [!TIP]
> Pour exposer une application web, on ne crée pas un LoadBalancer par
> Service : on en crée un seul, devant un contrôleur **Ingress** ou **Gateway**
> qui aiguille ensuite selon le nom de domaine et le chemin (chapitre III.3).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Passer la boutique à cinq copies, puis relire les règles d'un nœud
   (`minikube -p k8s-demystified ssh -- sudo iptables-save -t nat | grep
   'boutique/boutique:http ->'`). Quelles probabilités porte chaque règle ?
3. Dans un second terminal, lancer `minikube -p k8s-demystified tunnel`, puis
   regarder le Service LoadBalancer. Quelle adresse reçoit-il, et d'où
   vient-elle ?

## Ce qu'il faut retenir du chapitre

- **Un Service, c'est une adresse fixe et une liste.** L'adresse ne change
  pas ; la liste (EndpointSlice) suit les pods qui portent l'étiquette du
  sélecteur, et seules les adresses prêtes reçoivent du trafic.
- **Le DNS donne un nom à chaque Service.** `boutique` dans son espace de
  noms, `boutique.boutique` depuis un autre. Un espace de noms range les
  objets ; il n'isole pas le réseau.
- **Un nom externe coûte cher dans un pod.** Avec `ndots:5`, un nom de moins
  de cinq points passe d'abord par tous les domaines de recherche : 12
  requêtes au lieu de 2 dans le labo. Le point final l'évite.
- **Il n'y a personne au milieu.** kube-proxy écrit sur chaque nœud des règles
  qui envoient chaque nouvelle connexion à un pod tiré au hasard. Elles suivent
  la liste en une fraction de seconde : assez vite pour qu'un arrêt propre de
  quelques secondes couvre le délai.
- **ClusterIP, NodePort, LoadBalancer s'emboîtent.** Le dernier dépend de
  l'infrastructure : un cloud, ou MetalLB sur ses propres machines.
