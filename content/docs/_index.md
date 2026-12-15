---
title: Chapitres
weight: 1
bookFlatSection: true
---

# Chapitres

Bienvenue dans **K8s Demystified**. Le livre est organisé en cinq parties,
du pourquoi au comment ; chaque partie s'appuie sur la précédente.
Les chapitres paraissent un à un : un chapitre sans lien est en préparation.

**[Partie I — Comprendre le pourquoi](pourquoi/)**

- **I.1** [Des serveurs aux conteneurs](pourquoi/serveurs-conteneurs/)
- **I.2** [Docker en 20 minutes](pourquoi/docker/)
- **I.3** [L'orchestration](pourquoi/orchestration/)

**[Partie II — Les fondations](fondations/)**

- **II.1** [L'architecture d'un cluster](fondations/architecture/)
- **II.2** [Le modèle déclaratif](fondations/declaratif/)
- **II.3** [Le Pod, la brique de base](fondations/pod/)
- **II.4** [Deployments et ReplicaSets](fondations/deployments/)
- **II.5** [Services et réseau](fondations/services/)

**[Partie III — Faire tourner une vraie application](application/)**

- **III.1** [ConfigMaps et Secrets](application/configuration/)
- **III.2** [Le stockage : volumes, PV et PVC](application/stockage/)
- **III.3** [Ingress et exposition vers l'extérieur](application/ingress/)
- **III.4** [Health checks : liveness, readiness, startup](application/sondes/)
- **III.5** [Requests, limits et autoscaling](application/ressources/)
- **III.6** [Volumes et systèmes de fichiers en détail](application/volumes/)
- **III.7** [Traefik en détail](application/traefik/)

**[Partie IV — Exploiter au quotidien](exploitation/)**

- **IV.1** [kubectl, les commandes indispensables](exploitation/kubectl/)
- **IV.2** [Débugger un pod qui ne démarre pas](exploitation/debug/)
- **IV.3** [Logs, métriques et observabilité](exploitation/observabilite/)
- **IV.4** [Namespaces, RBAC et sécurité](exploitation/securite/)
- **IV.5** [Service mesh avec Istio](exploitation/istio/)
- **IV.6** [Les traces : OpenTelemetry et Tempo](exploitation/traces/)

**[Partie V — Industrialiser](industrialisation/)**

- **V.1** [Helm et Kustomize](industrialisation/helm-kustomize/)
- **V.2** [Helmfile](industrialisation/helmfile/)
- **V.3** [CI/CD et GitOps](industrialisation/gitops/)
- **V.4** [Cloud managé ou on-premise ?](industrialisation/cloud/)
- **V.5** [Secrets externes avec External Secrets Operator](industrialisation/external-secrets/)
- **V.6** [Helmfile dans Argo CD](industrialisation/argocd-helmfile/)
- **V.7** [Flux CD, l'autre GitOps](industrialisation/flux/)
- **V.8** [Écrire un opérateur](industrialisation/operateur/)

**[Annexes](annexes/)**

- **A** [Glossaire](annexes/glossaire/)
- **B** [Aide-mémoire kubectl](annexes/aide-memoire-kubectl/)
- **C** [Monter un labo local](annexes/labo-local/)
- **D** [Les pièges classiques et les idées reçues](annexes/pieges/)
- **E** [Kubernetes, une API avant tout : rusternetes](annexes/rusternetes/)
- **F** [Installer le plugin Helmfile d'Argo CD](annexes/argocd-helmfile/)
- **G** [Redémarrer quand la configuration change : Reloader](annexes/reloader/)
