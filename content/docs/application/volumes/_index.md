---
title: "III.6 Volumes et systèmes de fichiers en détail"
bookCollapseSection: true
weight: 6
---

# Chapitre III.6 — Volumes et systèmes de fichiers en détail

Le chapitre III.2 a donné à PostgreSQL un stockage qui dure. Celui-ci regarde
de plus près ce que voit un conteneur de ses fichiers : d'où ils viennent,
combien de temps ils vivent, qui a le droit de les lire, et combien de pods
peuvent les écrire à la fois.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), avec des conteneurs
busybox, PostgreSQL et la boutique.

## Le fil rouge : la boutique, verrouillée

| Situation | Ce qu'il faut savoir |
|---|---|
| Interdire à la boutique d'écrire sur son disque | couches, couche d'écriture, `readOnlyRootFilesystem` |
| PostgreSQL refuse de démarrer, racine fermée | où il écrit, et des `emptyDir` pour l'y autoriser |
| Un cache en mémoire | `emptyDir` `medium: Memory`, et la limite de mémoire |
| Donner au conteneur son nom, sa limite, un jeton | volume projeté, downward API |
| Un outil demande `hostPath` | ce qu'il voit du nœud |
| La boutique ne tourne pas en root | `runAsUser`, `fsGroup` |
| Deux serveurs PostgreSQL sur les mêmes fichiers | modes d'accès, `ReadWriteOncePod` |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Fichier écrit dans le conteneur, conteneur redémarré | disparu |
| PostgreSQL, racine en lecture seule | ne démarre pas ; deux `emptyDir` le réparent |
| La boutique, racine en lecture seule | rien ne change |
| 80 Mi dans un `emptyDir` en mémoire, limite de 64 Mi | `OOMKilled` ; les données restent dans le volume |
| `hostPath` `/etc` sur `controlplane` | `admin.conf` lisible : les clés du cluster |
| Secret en `0440`, utilisateur 1000, sans puis avec `fsGroup` | refusé, puis lu |
| `fsGroup` sur un volume NFS | non appliqué |
| `ReadWriteOnce` sur NFS, deux pods sur deux nœuds | les deux écrivent |
| `ReadWriteOncePod`, second pod | `Pending` |

## Plan du chapitre

1. [Les fichiers d'un conteneur](fichiers/) : couches, couche d'écriture,
   `readOnlyRootFilesystem`.
2. [Les volumes du pod](types/) : `emptyDir` en mémoire, volume projeté,
   downward API, `hostPath`.
3. [Droits et modes d'accès](acces/) : `runAsUser`, `fsGroup`, et les modes
   d'accès des réclamations.
