---
title: "A. Glossaire"
bookCollapseSection: true
weight: 1
---

# Annexe A — Glossaire

Le vocabulaire de Kubernetes, démystifié en une phrase par terme, avec le
chapitre où le terme est montré. Les termes sont rangés par thème, dans
l'ordre du livre, puis par ordre alphabétique ; un terme anglais garde son
nom anglais, celui que l'on lit dans `kubectl` et dans la documentation.

Chaque page se termine par les objets qu'elle définit, tels que le **labo
complet** ([annexe C.2](../labo-local/k8s-provisioner/)) les connaît : leur
nom court pour `kubectl`, leur groupe et leur version d'API, et s'ils sont
rangés dans un espace de noms. Le script commun
[`objets.sh`](objets.sh) les lit par `kubectl api-resources`.

## Plan de l'annexe

1. [Le cluster et ses objets](cluster/) : conteneurs, architecture, Pod,
   Deployment, Service (parties I et II).
2. [Faire tourner l'application](application/) : configuration, stockage,
   exposition, sondes, ressources, observabilité, sécurité (parties III et
   IV).
3. [Industrialiser](industrialiser/) : Helm, Kustomize, Helmfile, GitOps,
   Argo CD, Flux, secrets externes, cloud (partie V).
