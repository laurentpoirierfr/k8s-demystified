---
title: "C. Monter un labo local"
bookCollapseSection: true
weight: 3
---

# Annexe C — Monter un labo local

Chaque chapitre de ce livre a un exercice à faire sur un cluster. Le livre en
propose deux, à monter sur son poste :

| | Labo léger | Labo complet |
|---|---|---|
| Outil | minikube, pilote Podman | [k8s-provisioner](https://github.com/gilmararaujo/k8s-provisioner), Vagrant et VirtualBox |
| Forme | 3 nœuds, chacun un conteneur | 4 machines virtuelles : stockage, control plane, 2 workers |
| Prêt en | une minute | bien plus longtemps : quatre VM à créer, puis toute la plateforme à installer |
| Mémoire | quelques Go | 20 Go |
| Ce qu'il contient | Kubernetes, metrics-server, un stockage local | Kubernetes installé par kubeadm, et une plateforme : adresses LoadBalancer, stockage NFS, Istio, Vault, cert-manager, Prometheus, Grafana, Argo CD… |
| Pour | les parties I et II | les parties III à V |

Le labo léger suffit pour comprendre ce qu'est un pod ou un Deployment ; on le
crée et on le jette sans y penser. Les parties III à V ont besoin de ce qu'un
vrai cluster d'entreprise fournit autour de Kubernetes : une adresse pour
exposer un service, un stockage partagé, un coffre à secrets, une chaîne
d'observabilité, un outil de déploiement GitOps. Le labo complet les installe
tous.

## Plan de l'annexe

1. [Le labo léger : minikube](minikube/) : `make labo`, ce qu'il contient, et
   ses limites.
2. [Le labo complet : k8s-provisioner](k8s-provisioner/) : prérequis, création,
   et ce qu'il apporte aux parties III à V.
3. [Choisir son labo](choisir/) : minikube, kind, k3d, k8s-provisioner ou un
   cluster dans le cloud.
