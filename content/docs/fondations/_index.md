---
title: "II. Les fondations"
bookCollapseSection: true
weight: 2
---

# Partie II — Les fondations

Les concepts de base, sans lesquels le reste n'a pas de sens.

- **II.1** [L'architecture d'un cluster](architecture/) : control plane, nodes, etcd, kubelet : qui fait quoi dans le port.
- **II.2** [Le modèle déclaratif](declaratif/) : on décrit l'état voulu, Kubernetes s'occupe d'y arriver, comme un thermostat.
- **II.3** [Le Pod, la brique de base](pod/) : un ou plusieurs conteneurs qui partagent réseau et volumes, et pourquoi on n'en crée presque jamais à la main.
- **II.4** [Deployments et ReplicaSets](deployments/) : déployer, passer à l'échelle, mettre à jour sans coupure et revenir en arrière.
- **II.5** [Services et réseau](services/) : comment les pods se trouvent entre eux malgré des adresses qui changent.
