---
title: "II.2 Le modèle déclaratif"
bookCollapseSection: true
weight: 2
---

# Chapitre II.2 — Le modèle déclaratif

Jusqu'ici, la boutique a été lancée par des commandes : `kubectl run`,
`create`, `scale`. Ce n'est pas ainsi qu'on travaille avec Kubernetes. On
**décrit** l'état voulu dans des fichiers, les **manifestes**, et on laisse
Kubernetes faire en sorte que le cluster leur ressemble. C'est le modèle
déclaratif, et l'image qui le résume est celle d'un thermostat : on règle la
température voulue, pas le temps de chauffe.

## Le fil rouge : la boutique décrite dans un fichier

La boutique et sa base tiennent désormais dans un seul fichier,
[`boutique.yaml`](manifeste/boutique.yaml) : un espace de noms, deux
Deployments, deux Services. Ce fichier sera enrichi au fil de la partie III.

| Situation | Avec des commandes | Avec le fichier |
|---|---|---|
| On relance la même installation | `create` refuse : « already exists » | `apply` répond « unchanged » |
| Quelqu'un a modifié le cluster à la main | on ne le sait pas | `kubectl diff` montre l'écart, `apply` l'efface |
| On veut savoir ce qui est installé, et pourquoi | il faut relire l'historique du terminal | il suffit de lire le fichier, et son historique git |

Résultats clés des démonstrations, dans le labo :

| Geste | Résultat |
|---|---|
| `create deployment` deux fois | la seconde est refusée : `already exists` |
| `apply -f boutique.yaml` deux fois | 5 objets `created`, puis 5 `unchanged` |
| Après un Service supprimé et 4 copies à la main | `apply` recrée le Service, ramène à 2 copies, ne touche pas au reste |
| `kubectl diff` après `kubectl scale --replicas=5` | `- replicas: 5` / `+ replicas: 2` |
| Un pod supprimé | recréé par le contrôleur, sans rien faire |
| Le Deployment supprimé | toujours absent 20 s plus tard, jusqu'au prochain `apply` |

## Plan du chapitre

1. [Impératif ou déclaratif](imperatif/) : une commande ou un fichier, et
   pourquoi le fichier gagne.
2. [Anatomie d'un manifeste](manifeste/) : `apiVersion`, `kind`, `metadata`,
   `spec` et `status`, sur le manifeste de la boutique.
3. [Kubernetes corrige l'écart](ecart/) : `kubectl diff`, la dérive, et les
   deux boucles qui ramènent le cluster à l'état voulu.
