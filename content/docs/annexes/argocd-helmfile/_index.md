---
title: "F. Installer le plugin Helmfile d'Argo CD"
bookCollapseSection: true
weight: 6
---

# Annexe F — Installer le plugin Helmfile d'Argo CD

Argo CD ne lit pas de helmfile. Le chapitre
[V.6](../../industrialisation/argocd-helmfile/) lui en fait lire un, par un
**plugin de gestion de configuration** : un conteneur ajouté au
repo-server d'Argo CD. Cette annexe l'installe dans le labo complet, le
vérifie, le dépanne et le retire.

| | |
|---|---|
| Image | `ghcr.io/helmfile/helmfile:v1.8.3`, figée par son empreinte (Helm 4.3.1) |
| Configuration | [`plugin.yaml`](plugin.yaml) : une ConfigMap |
| Conteneur | [`repo-server-patch.yaml`](repo-server-patch.yaml) : un patch du Deployment `argocd-repo-server` |
| Script | `labo/argocd-helmfile.sh installe`, `etat`, `supprime` |
| Raccourci | `make labo-complet-plugin-helmfile` |

## Plan de l'annexe

1. [Installer le plugin](installer/) : les trois pièces, et ce qui les fait
   marcher.
2. [Vérifier, dépanner, retirer](verifier/) : où lire les erreurs, et ce qui
   arrive sans plugin.
