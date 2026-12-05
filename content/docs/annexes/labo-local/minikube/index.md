---
title: "C.1 Le labo léger : minikube"
weight: 1
---

# C.1 Le labo léger : minikube

## Trois nœuds sur le poste

Le labo léger est un cluster [minikube](https://minikube.sigs.k8s.io/) de
trois nœuds. Avec le pilote Podman, minikube ne crée pas de machines
virtuelles : chaque nœud est un **conteneur**, qui fait tourner à l'intérieur
un kubelet et containerd. C'est léger et rapide, au prix de quelques
différences avec un vrai cluster, décrites plus bas.

![Le labo léger : trois conteneurs Podman jouent chacun un nœud ; le premier porte le control plane, les deux autres les applications](labo-leger.svg)

## Le créer et s'en servir

Prérequis : [minikube](https://minikube.sigs.k8s.io/docs/start/), `kubectl`
et Podman (ou Docker, avec `DRIVER=docker`). Les versions du livre sont dans
[`versions.env`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/versions.env).
Depuis la racine du dépôt du livre :

```bash
make labo           # crée ou redémarre le cluster (une minute)
make labo-image     # construit l'image de la boutique, la charge dans les nœuds
make labo-essai     # vérifie que la boutique et sa base tournent
make labo-arrete    # l'arrête, sans rien perdre
make labo-supprime  # le supprime
```

Le contexte `kubectl` s'appelle `k8s-demystified` ; les démonstrations le
passent explicitement (`kubectl --context k8s-demystified …`). Le script
[`labo/labo.sh`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/labo/labo.sh)
réserve en plus le premier nœud au control plane, comme dans un vrai cluster.

## La démonstration

Le script [`demo.sh`](demo.sh) décrit le labo tel qu'il tourne. Sortie
complète : [`resultats.txt`](resultats.txt).

```text
== 1. Versions
Kubernetes v1.37.0, minikube v1.39.0, pilote podman

== 2. Les nœuds
NŒUD                  IP             VERSION   RUNTIME
k8s-demystified       192.168.67.2   v1.37.0   containerd://2.3.4
k8s-demystified-m02   192.168.67.3   v1.37.0   containerd://2.3.4
k8s-demystified-m03   192.168.67.4   v1.37.0   containerd://2.3.4
réservé au control plane : node-role.kubernetes.io/control-plane:NoSchedule
ajoutés par minikube : metrics-server storage-provisioner

== 3. Sur la machine : un conteneur par nœud
  k8s-demystified	gcr.io/k8s-minikube/kicbase:v0.0.51
  k8s-demystified-m02	gcr.io/k8s-minikube/kicbase:v0.0.51
  k8s-demystified-m03	gcr.io/k8s-minikube/kicbase:v0.0.51
```

Les trois nœuds sont trois conteneurs de la même image `kicbase`, lancés par
Podman sur le poste. Vus dans k9s (`k9s -c nodes`) :

![k9s, vue des nœuds du labo léger : trois nœuds Ready, dont le control plane, chacun annonçant 16 processeurs](k9s-noeuds.svg)

## Ses limites

```text
== 4. Ce que le labo léger n'a pas
Service LoadBalancer, 10 s après : EXTERNAL-IP = (aucune, en attente)
StorageClass par défaut : standard (k8s.io/minikube-hostpath)
```

| Limite | Conséquence | Où le labo complet fait mieux |
|---|---|---|
| Pas d'adresse LoadBalancer | un Service `LoadBalancer` reste en attente ; on passe par `port-forward` | MetalLB donne une vraie adresse (III.3) |
| Stockage local à un nœud (`hostPath`) | un volume ne suit pas un pod qui change de nœud | NFS, partagé entre les nœuds (III.2, III.6) |
| Capacité des nœuds | chaque nœud annonce toute la machine hôte (16 processeurs ici) | chaque VM a sa vraie mémoire et ses vrais processeurs (III.5) |
| Pas de plateforme autour | ni maillage, ni coffre à secrets, ni observabilité | Istio, Vault, Prometheus, Grafana, Argo CD (IV, V) |

> [!TIP]
> Le labo léger se jette sans regret : `make labo-supprime && make labo`
> repart d'un cluster vierge en une minute. C'est le bon réflexe quand un
> exercice a laissé le cluster dans un état douteux.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Entrer dans un nœud : `minikube -p k8s-demystified ssh -n k8s-demystified-m02`,
   puis `sudo crictl ps`. Qu'y tourne-t-il ?
3. Ajouter un quatrième nœud : `minikube -p k8s-demystified node add`. Combien
   de temps faut-il pour qu'il soit `Ready` ? Le retirer ensuite avec
   `minikube -p k8s-demystified node delete <nom>`.

La [page suivante](../k8s-provisioner/) monte le labo complet.
