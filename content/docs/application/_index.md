---
title: "III. Faire tourner une vraie application"
bookCollapseSection: true
weight: 3
---

# Partie III — Faire tourner une vraie application

D'un pod isolé à une application complète, configurée et exposée.

- **III.1** [ConfigMaps et Secrets](configuration/) : sortir la configuration et les mots de passe de l'image.
- **III.2** [Le stockage : volumes, PV et PVC](stockage/) : garder les données de PostgreSQL quand le pod redémarre.
- **III.3** [Ingress et exposition vers l'extérieur](ingress/) : un nom de domaine et HTTPS pour l'API de la boutique.
- **III.4** [Health checks : liveness, readiness, startup](sondes/) : sondes liveness, readiness et startup : redémarrer ce qui est bloqué, n'envoyer du trafic qu'à ce qui est prêt.
- **III.5** [Requests, limits et autoscaling](ressources/) : réserver le processeur et la mémoire, et ajouter des pods quand la charge monte (HPA).
- **III.6** [Volumes et systèmes de fichiers en détail](volumes/) : ce que voit un conteneur de ses fichiers, d'où ils viennent, et qui peut les écrire.
- **III.7** [Traefik en détail](traefik/) : routes, middlewares, certificats, TLS mutuel.
