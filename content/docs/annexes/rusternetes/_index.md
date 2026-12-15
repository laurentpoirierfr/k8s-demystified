---
title: "E. Kubernetes, une API avant tout : rusternetes"
bookCollapseSection: true
weight: 5
---

# Annexe E — Kubernetes, une API avant tout : rusternetes

Kubernetes n'est pas un programme : c'est une **API**, un contrat. Les
programmes de la CNCF (kube-apiserver, kubelet…) en sont l'implémentation
de référence ; EKS, AKS ou GKE en font tourner leurs propres versions. Si
le contrat est bien tenu, n'importe quel logiciel qui le parle se pilote
avec le même `kubectl` et les mêmes manifestes.

[rusternetes](https://calfonso.github.io/rusternetes/) le montre par
l'absurde : une réimplémentation complète de Kubernetes, écrite en Rust,
qui tient en **un seul processus**, garde son état dans un fichier SQLite,
et embarque une console web. Le projet annonce passer les 462 tests de
conformité de Kubernetes 1.37 ; le livre ne l'a pas vérifié.

## La VM de rusternetes

rusternetes est du code tiers, récent : il est construit et lancé dans une
**VM dédiée**, à part du labo complet, jamais sur le poste.

| | |
|---|---|
| Version | commit `a9e82f1` de la branche `main` (pas d'étiquette publiée), dans `versions.env` |
| VM | Debian 13, 8 Go, 6 processeurs, `192.168.56.40` ([`Vagrantfile`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/labo/rusternetes/Vagrantfile)) |
| Construction | Docker, Rust (stable), Node ; binaire tout-en-un et console, dans la VM ([`provision.sh`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/labo/rusternetes/provision.sh)) |
| Lancement | service systemd, port 6443, sans TLS ni authentification (réglages par défaut du mode tout-en-un) |
| Commandes | `make labo-rusternetes`, `-etat`, `-journal`, `-arrete`, `-supprime` |
| kubectl | `export KUBECONFIG=~/.kube/config-rusternetes` |
| Console | `http://192.168.56.40:6443/console/` |

Construite de zéro, la VM est prête en **30 minutes** (29 min 47 s, dont
l'essentiel pour compiler rusternetes en release, avec Rust 1.100.1).
Deux réglages ont été ajoutés à ce que dit la documentation du projet : le
réseau Docker `rusternetes-network`, que le binaire ne crée pas lui-même
sans plugin réseau, et la construction de la console, qui n'est pas
incluse dans le binaire.

## Plan de l'annexe

1. [La même API, une autre implémentation](api/) : la boutique, telle
   quelle, sur rusternetes.
2. [La console web](console/) : ce que montre un cluster quand l'API est
   tout ce qu'on lit.
3. [Ce qui diffère](ecarts/) : colonnes, sécurité par défaut,
   NetworkPolicy, et ce que vaut la conformité.
