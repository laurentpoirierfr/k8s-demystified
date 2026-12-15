---
title: "D. Les pièges classiques et les idées reçues"
bookCollapseSection: true
weight: 4
---

# Annexe D — Les pièges classiques et les idées reçues

Ce qui surprend tout le monde la première fois. Chaque piège est montré
dans le **labo complet** ([annexe C.2](../labo-local/k8s-provisioner/)),
avec l'idée reçue qui y mène, ce qui se passe vraiment, et ce qu'il faut
faire à la place. Les démonstrations travaillent dans l'espace de noms
`pieges`, supprimé à la fin.

| Idée reçue | Ce qui se passe | Page |
|---|---|---|
| Un Secret est chiffré | il est en base64 : lisible par qui peut le lire | D.1 |
| Changer la ConfigMap change la configuration | les variables gardent l'ancienne valeur | D.1 |
| `yes` et `1.10` sont des textes | YAML en fait un booléen et un nombre | D.1 |
| `busybox`, c'est une image | c'est `docker.io/library/busybox:latest`, retéléchargée à chaque démarrage | D.1 |
| Sans requests, le pod prend ce qu'il faut | il passe en dernier, et part en premier | D.2 |
| Un pod trop gros attend qu'une place se libère | il attend pour toujours | D.2 |
| Une limit de mémoire ralentit le conteneur | elle le tue : `OOMKilled`, code 137 | D.2 |
| La sonde liveness protège l'application | trop pressée, elle l'empêche de démarrer | D.2 |
| Un Service qui existe a des pods derrière lui | une faute dans le sélecteur, et il n'a personne | D.3 |
| `port` et `targetPort`, c'est pareil | le Service envoie vers un port où rien n'écoute | D.3 |
| Un pod supprimé revient | seulement s'il a un contrôleur | D.3 |
| `kubectl delete` arrête le pod tout de suite | un PID 1 qui ignore SIGTERM attend 30 s | D.3 |

## Plan de l'annexe

1. [La configuration et les images](configuration/) : Secret, ConfigMap,
   YAML, tags.
2. [Les ressources et les sondes](ressources/) : requests, limits, QoS,
   liveness.
3. [Le réseau et le cycle de vie](reseau/) : sélecteurs, ports, pods sans
   contrôleur, arrêt.
