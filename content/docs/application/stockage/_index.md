---
title: "III.2 Le stockage : volumes, PV et PVC"
bookCollapseSection: true
weight: 2
---

# Chapitre III.2 — Le stockage : volumes, PV et PVC

Un pod est jetable : Kubernetes le remplace quand il veut, sur le nœud qu'il
veut. Pour l'API de la boutique, c'est une force. Pour sa base de données,
c'est une menace : les fichiers de PostgreSQL doivent survivre au conteneur,
au pod, et au nœud. Ce chapitre donne à la base un stockage qui dure, regarde
ce que Kubernetes cache derrière une **réclamation de volume**, et présente le
contrôleur fait pour les applications qui gardent un état : le
**StatefulSet**.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), dont le serveur NFS est
partagé par tous les nœuds.

## Le fil rouge : la boutique ne doit pas oublier ses commandes

On vend deux moulins : le stock passe de 3 à 1. Puis PostgreSQL redémarre,
ou son pod change de nœud. Le stock vaut-il toujours 1 ?

| Situation | Ce qu'il faut savoir |
|---|---|
| Le conteneur de PostgreSQL redémarre | où sont ses fichiers, et combien de temps ils vivent |
| Le pod est recréé sur un autre nœud | quel stockage le suit |
| L'équipe demande 1 Gi | qui fournit le volume, et ce que garantit la taille |
| On supprime la réclamation, ou l'espace de noms | ce que deviennent les données |
| PostgreSQL a besoin d'un nom et d'un disque à lui | le StatefulSet, son Service sans tête, et une sauvegarde |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Sans volume, conteneur redémarré | base vide, sans aucune erreur |
| `emptyDir`, pod recréé sur un autre nœud | base vide |
| Réclamation (NFS), pod recréé sur un autre nœud | stock et commandes intacts |
| Réclamation servie par le provisionneur | liée en moins d'une demi-seconde |
| 300 Mo écrits dans une réclamation de 100 Mi | accepté : NFS ne limite pas |
| Réclamation supprimée, `Retain` | volume gardé mais `Released` ; le récupérer est manuel |
| StatefulSet à 3 copies | créées une à une ; 3 bases indépendantes, pas une base répliquée |
| StatefulSet supprimé puis recréé | réclamations gardées, base retrouvée |

## Plan du chapitre

1. [Des données qui survivent au pod](volume/) : sans volume, `emptyDir`,
   réclamation.
2. [La réclamation, le volume et la classe](pvc/) : provisionnement
   dynamique, taille, politique de récupération.
3. [Le StatefulSet](statefulset/) : des pods qui gardent un nom et un disque,
   et une sauvegarde programmée.
