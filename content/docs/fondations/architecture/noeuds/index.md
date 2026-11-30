---
title: "II.1.2 Les nœuds : les navires"
weight: 2
---

# II.1.2 Les nœuds : les navires

## À bord d'un nœud

Un **nœud** est une machine, physique ou virtuelle, qui porte des pods. La
capitainerie décide ; le nœud exécute. Trois programmes y travaillent pour
Kubernetes :

![Anatomie d'un nœud : le kubelet lit ses pods sur le serveur d'API et les fait lancer par containerd ; kube-proxy traduit les Services en règles réseau ; le plugin réseau relie les pods](noeud.svg)

| Programme | Rôle | Dans le port |
|---|---|---|
| `kubelet` | lit, sur le serveur d'API, les pods placés sur son nœud ; les fait lancer ; renvoie leur état, et un signe de vie toutes les 10 s | le capitaine du navire |
| `containerd` | le moteur de conteneurs : tire les images, lance les conteneurs (chapitre I.2), sur ordre du kubelet, par l'interface CRI | l'équipage |
| `kube-proxy` | traduit chaque Service en règles réseau du noyau, pour qu'une adresse de Service mène à l'une de ses copies | le balisage du port |

S'y ajoute un **plugin réseau** (CNI), ici kindnet, qui donne une adresse à
chaque pod et relie les pods d'un nœud à l'autre. Le kubelet et containerd
sont des services du système ; kube-proxy et le plugin réseau tournent
eux-mêmes en pods, sur chaque nœud.

## La démonstration

Le script [`demo.sh`](demo.sh) place deux copies de la boutique sur le nœud
`k8s-demystified-m02`, puis l'observe. Sortie complète :
[`resultats.txt`](resultats.txt).

**Ce qu'annonce le nœud** :

```text
  capacité   cpu      16
  capacité   memory   63356972Ki
  capacité   pods     110
  allouable  cpu      16
  allouable  memory   63356972Ki
  allouable  pods     110
  noyau 7.0.0-44-generic, runtime containerd://2.3.4, kubelet v1.37.0
```

Le nœud déclare sa **capacité** et la part **allouable** aux pods. Le
planificateur ne place un pod que là où il reste de la place allouable
(chapitre III.5). Deux remarques sur le labo :

- Chaque nœud annonce toute la machine hôte (16 processeurs, 60 Gio), et
  non les 2 processeurs et 3 Gio demandés à minikube : avec le pilote Podman,
  les limites du nœud ne lui sont pas visibles. Les trois nœuds croient donc
  chacun disposer de toute la machine.
- La capacité et la part allouable sont égales : rien n'est réservé au
  système. Sur un vrai nœud, le kubelet en retient une partie
  (`kube-reserved`, `system-reserved`) pour ne pas affamer le système.

**À bord**, sur le nœud lui-même (`minikube ssh`) :

```text
  kubelet : active, containerd : active
  conteneurs (sudo crictl ps) :
    demo-noeud   boutique       running
    demo-noeud   boutique       running
    kube-system  kindnet-cni    running
    kube-system  kube-proxy     running
```

`crictl` interroge containerd directement, sans passer par Kubernetes : on y
voit les deux copies de la boutique, et les pods qui font tourner le réseau
du nœud.

**Le battement de cœur** du nœud est un objet *Lease*, que le kubelet
renouvelle :

```text
  bail renouvelé à  2026-11-30T20:06:39.936988Z
  puis à            2026-11-30T20:06:50.086692Z
  intervalle : 10.1 s
```

Tant que le bail est renouvelé, le nœud est vivant aux yeux du control plane.
La page suivante arrête le kubelet, et mesure le temps que met le cluster à
s'en apercevoir.

**kube-proxy** : un Service n'est pas un programme, ce sont des règles.

```text
  adresse du Service : 10.109.53.237:8080
  copies derrière lui : 10.244.1.40 10.244.1.39
  règles iptables qui le mentionnent sur k8s-demystified-m02 : 8
  et sur k8s-demystified, qui ne porte aucune copie : 8
  et sur k8s-demystified-m03, qui ne porte aucune copie : 8
```

Les mêmes 8 règles existent sur **chaque** nœud, même sur ceux qui ne portent
aucune copie : un pod de n'importe quel nœud peut ainsi joindre le Service.
Le chapitre II.5 entrera dans ces règles.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. `kubectl describe node k8s-demystified-m02` : retrouver la capacité, les
   pods qui y tournent et la part de processeur qu'ils demandent.
3. Sur un nœud (`minikube -p k8s-demystified ssh -n k8s-demystified-m03`),
   lancer `sudo crictl images` : quelles images s'y trouvent, et pourquoi
   celle de la boutique y est-elle déjà ?

La [page suivante](../parcours/) suit un pod de bout en bout.
