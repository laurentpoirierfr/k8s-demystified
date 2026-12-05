---
title: "C.3 Choisir son labo"
weight: 3
---

# C.3 Choisir son labo

## Les façons de faire tourner Kubernetes sur un poste

Le livre a retenu deux labos, mais il en existe d'autres, et chacun a sa place.
Tous font tourner un vrai Kubernetes : les manifestes du livre y fonctionnent
de la même façon. Ce qui change, c'est ce qu'ils simulent du cluster autour.

| Outil | Les nœuds sont… | Atouts | Limites |
|---|---|---|---|
| [minikube](https://minikube.sigs.k8s.io/) (labo léger) | des conteneurs, ou des VM selon le pilote | un nœud ou plusieurs, des modules prêts à activer | pas d'adresse LoadBalancer sans `minikube tunnel` |
| [kind](https://kind.sigs.k8s.io/) | des conteneurs | très rapide ; pensé pour les tests et la CI | peu de chose autour de Kubernetes |
| [k3d](https://k3d.io/) | des conteneurs, avec la distribution k3s | très léger ; un Ingress (Traefik) inclus | k3s n'est pas tout à fait le Kubernetes de kubeadm |
| [k8s-provisioner](https://github.com/gilmararaujo/k8s-provisioner) (labo complet) | des machines virtuelles | kubeadm, et toute une plateforme d'entreprise | 20 Go de mémoire, VirtualBox, et du temps |
| un cluster géré par un cloud | des machines du fournisseur | le vrai service, avec sa console | il se paie à l'heure, et sa plateforme est à installer |

## Quel labo pour quel chapitre

| Partie | Ce qu'il faut | Labo |
|---|---|---|
| I. Comprendre le pourquoi | Podman ou Docker ; un cluster pour le chapitre I.3 | léger |
| II. Les fondations | plusieurs nœuds, un control plane observable | léger |
| III. Faire tourner une vraie application | adresses LoadBalancer, stockage partagé, certificats, mesures de charge réalistes | complet |
| IV. Exploiter au quotidien | Prometheus, Grafana, Loki, RBAC avec un vrai fournisseur d'identité, Istio | complet |
| V. Industrialiser | registre et CI internes, Argo CD, Vault | complet |

Les deux labos peuvent coexister sur un même poste, s'il a la mémoire pour les
deux : le léger s'appelle par le contexte `k8s-demystified`, le complet par le
fichier `~/.kube/config-k8s-lab`.

> [!TIP]
> Dans le doute, commencer par le labo léger. Il suffit pour toute la
> partie II, et l'on ne monte le labo complet qu'au moment d'aborder la
> partie III, quand ses outils deviennent le sujet.

## Ce qu'il faut retenir de l'annexe

- **Deux labos, deux usages.** minikube pour comprendre Kubernetes lui-même,
  vite et sans regret ; k8s-provisioner pour travailler avec ce qu'une
  entreprise installe autour.
- **Un labo se jette.** Le léger se recrée en une minute ; un exercice qui a mal
  tourné ne se répare pas, il se recommence sur un cluster neuf.
- **Le labo léger triche un peu.** Pas d'adresse LoadBalancer, un stockage
  local à un nœud, et des nœuds qui croient disposer de toute la machine.
- **Le labo complet est un vrai cluster kubeadm.** Quatre VM, un réseau Calico,
  MetalLB, NFS, Vault, Istio, l'observabilité et Argo CD, chacun traité dans
  son chapitre.
- **Un labo n'est pas une production.** Ses raccourcis de sécurité sont
  assumés et documentés ; ils montrent ce qu'il faudrait durcir ailleurs.
