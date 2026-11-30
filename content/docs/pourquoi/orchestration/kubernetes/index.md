---
title: "I.3.3 Kubernetes, et quand s'en passer"
weight: 3
---

# I.3.3 Kubernetes, et quand s'en passer

## D'où vient Kubernetes

Google faisait tourner ses services en conteneurs bien avant Docker, sur un
orchestrateur interne appelé **Borg**. Kubernetes en reprend les idées : état
voulu, contrôleurs, planificateur. Google l'a publié en logiciel libre en
2014, puis l'a confié en 2015 à la **Cloud Native Computing Foundation**
(CNCF), une fondation de la Linux Foundation. Il n'appartient donc à aucun
fournisseur : AWS, Microsoft, Google et les autres en vendent chacun une
version gérée, et il tourne aussi bien dans une salle machine que sur un
portable.

Le nom vient du grec *kubernêtês*, le **timonier** : celui qui tient la barre,
d'où la roue de gouvernail du logo. On l'abrège en **k8s** : un k, huit
lettres, un s. L'image du port, posée au
[chapitre I.1](../../serveurs-conteneurs/limites/), n'est donc pas une
coïncidence.

## Ce que Kubernetes apporte

Les six gestes de la [page précédente](../orchestrateur/) ne sont qu'un début.
Kubernetes fournit, dans un même outil et avec la même façon de les décrire :

| Besoin | Ce que fournit Kubernetes | Dans le livre |
|---|---|---|
| Placer et remplacer les copies | planificateur, contrôleurs | II.1, II.4 |
| Les joindre | Services, noms DNS internes | II.5 |
| Les exposer au monde | Ingress, Gateway API | III.3 |
| Leur donner configuration et secrets | ConfigMaps, Secrets | III.1 |
| Garder leurs données | volumes persistants | III.2 |
| Savoir si elles vont bien | sondes de vie et de disponibilité | III.4 |
| Ajuster leur nombre à la charge | autoscaling horizontal | III.5 |
| Isoler les équipes | espaces de noms, RBAC | IV.4 |

Et surtout, **tout se décrit dans des fichiers** : l'état voulu de toute une
application tient dans quelques manifestes versionnés, que l'on applique sur
le labo, la recette ou la production. C'est ce qui rend possibles Helm,
Helmfile et le GitOps de la partie V.

## Ce que Kubernetes coûte

Kubernetes n'est pas gratuit, même quand le logiciel l'est :

- **Il faut l'apprendre.** Une vingtaine de notions avant d'être à l'aise,
  c'est l'objet de ce livre.
- **Il faut l'exploiter.** Un cluster se met à jour, se surveille et se
  sécurise. Un cluster géré par le cloud (EKS, AKS, GKE) en prend une grande
  part ; un cluster sur site, aucune.
- **Il ajoute des pièces.** Un problème peut venir de l'application, de son
  image, du réseau du cluster, d'un nœud ou d'une configuration. Le
  chapitre IV.2 apprend à les distinguer.

## Quand s'en passer

![Trois façons de faire tourner des conteneurs : une machine avec Compose ou systemd, un service managé de conteneurs, ou Kubernetes, de la plus simple à la plus souple](choisir.svg)

| Situation | Choix raisonnable |
|---|---|
| Une application, un serveur, une courte coupure acceptable | une machine : `--restart`, systemd ou Docker Compose |
| Quelques API HTTP, sans équipe pour gérer une plateforme | un service managé de conteneurs (Cloud Run, ECS Fargate, Azure Container Apps) |
| Beaucoup de services, plusieurs équipes, plusieurs environnements, des besoins de stockage, de réseau ou de sécurité particuliers | Kubernetes, géré par un cloud ou sur site |

Il existe d'autres orchestrateurs, comme Nomad ou Docker Swarm, mais
Kubernetes est devenu la référence : c'est lui que proposent tous les clouds,
et lui qu'attendent les outils (Helm, Argo CD, Prometheus). Le chapitre V.4
reviendra sur le choix entre un cluster géré et un cluster sur site.

> [!TIP]
> La bonne question n'est pas « faut-il Kubernetes ? » mais « qui va
> l'exploiter ? ». Une plateforme Kubernetes partagée par plusieurs équipes
> vaut son coût ; un cluster pour une seule petite application, rarement.

## Exercice

1. Dans le labo, lister tout ce que Kubernetes fait déjà tourner pour
   lui-même : `kubectl get pods -A -o wide`. Sur quels nœuds tournent les
   composants du control plane ? Reconnaît-on des noms des chapitres à venir ?
2. Lister les types de ressources que connaît le cluster :
   `kubectl api-resources | wc -l`, puis `kubectl api-resources | head -30`.
   Lesquelles a-t-on déjà croisées dans ce chapitre ?

## Ce qu'il faut retenir du chapitre

- **Une machine sait relancer ses conteneurs ; elle ne voit pas les autres.**
  `--restart` couvre le plantage d'un processus, pas la panne d'un serveur, ni
  le placement, ni la mise à l'échelle.
- **Un orchestrateur réconcilie un état voulu avec l'état observé, en
  permanence.** On ne lui donne pas d'ordres : on lui décrit le résultat, et
  ses contrôleurs corrigent les écarts.
- **Kubernetes remplace, ajuste, déplace, répartit et met à jour.** Dans le
  labo : une copie supprimée recréée en 90 ms, six copies sur un Service, un
  retour arrière en une commande.
- **Un pod sans contrôleur n'est pas protégé.** Kubernetes refuse même de le
  déplacer ; une vraie application passe toujours par un contrôleur.
- **Kubernetes vaut son coût quand il est partagé.** Pour une petite
  application, une machine ou un service managé suffisent ; ce livre construit
  la plateforme qui sert à toutes les autres.
