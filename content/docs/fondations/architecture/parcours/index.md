---
title: "II.1.3 Le parcours d'un pod"
weight: 3
---

# II.1.3 Le parcours d'un pod

## De kubectl run au conteneur qui tourne

On lance `kubectl run p1 --image=…boutique:0.1.0`. Voici, dans l'ordre, qui
fait quoi :

![Parcours d'un pod : kubectl écrit le pod, le planificateur y inscrit un nœud, le kubelet de ce nœud le fait lancer par containerd et renvoie son état ; chacun observe le serveur d'API](sequence.svg)

1. `kubectl` envoie le pod au serveur d'API, qui l'enregistre dans etcd et
   répond aussitôt : le pod existe, **sans nœud**. Rien ne tourne encore.
2. Le planificateur, qui observe les pods sans nœud, en voit un nouveau. Il
   choisit un nœud, et écrit son choix sur le serveur d'API (un *binding*).
3. Le kubelet de ce nœud, qui observe les pods qui lui sont attribués, le
   voit arriver. Il le fait lancer par containerd, puis écrit son état.

Personne n'a appelé personne. Chaque composant **observe** les ressources qui
le concernent (un *watch* sur le serveur d'API) et **écrit** sa décision. C'est
la boucle de réconciliation du [chapitre I.3](../../../pourquoi/orchestration/orchestrateur/),
répartie entre plusieurs composants. C'est aussi ce qui rend le cluster
robuste : chaque pièce peut s'arrêter et reprendre, en relisant simplement
l'état.

## La démonstration

Le script [`demo.sh`](demo.sh) suit la création d'un pod, puis arrête tour à
tour le planificateur, le kubelet d'un nœud et le serveur d'API du labo, et les
remet en route. Sortie complète : [`resultats.txt`](resultats.txt).

> [!WARNING]
> Cette démonstration arrête des composants du cluster. Elle les remet en
> route à la fin, même en cas d'erreur, mais ne se lance que sur le labo,
> jamais sur un cluster partagé.

**1. La création, relevée en continu** (état du pod à chaque changement) :

```text
     95 ms  nœud=k8s-demystified-m02  phase=Pending  conteneur=waiting
    605 ms  nœud=k8s-demystified-m02  phase=Running  conteneur=running
événements du pod :
  planificateur      Scheduled
  kubelet            Pulled
  kubelet            Created
  kubelet            Started
```

À la première lecture, 95 ms après la commande, le pod était déjà placé : le
planificateur a décidé plus vite que le relevé (une lecture toutes les
quelques dizaines de millisecondes). Le conteneur tourne à 605 ms, l'image
étant déjà présente sur le nœud. Les événements montrent les deux acteurs : le
planificateur place, le kubelet tire l'image, crée et démarre le conteneur.

**2. Sans planificateur** (son fichier retiré de `/etc/kubernetes/manifests`) :

```text
planificateur arrêté
20 s plus tard : p2 est Pending, nœud : (aucun)
planificateur remis : p2 placé sur k8s-demystified-m03 1906 ms plus tard
```

Le pod est créé, enregistré, mais personne ne lui choisit de nœud : il reste
`Pending`, sans message d'erreur, puisqu'aucun composant ne s'en occupe. Dès
que le planificateur revient, il relit l'état, trouve le pod en attente et le
place. Les 1,9 s comptent le redémarrage du planificateur lui-même.

**3. Sans kubelet** sur le nœud m02, qui porte la copie `p3` :

```text
kubelet arrêté sur k8s-demystified-m02
nœud déclaré NotReady au bout de 53 s
le conteneur de p3 tourne-t-il encore ? oui
répond-il ? oui
kubelet relancé : nœud de nouveau Ready
```

Le nœud ne renouvelle plus son bail. Le control plane attend un délai de
grâce avant de le déclarer `NotReady` : 53 s mesurées ici. Pendant ce temps,
et après, **le conteneur continue de tourner et de répondre** : containerd n'a
pas besoin du kubelet pour le faire vivre. Un nœud `NotReady` n'est donc pas
forcément un nœud en panne ; c'est un nœud dont on n'a plus de nouvelles. Au
bout de 5 minutes de plus, Kubernetes recréerait ses pods ailleurs
([chapitre I.3](../../../pourquoi/orchestration/orchestrateur/)), au risque
d'en avoir deux copies si l'ancienne tourne encore.

**4. Sans serveur d'API** :

```text
$ kubectl get pods
The connection to the server <ip>:8443 was refused
la boutique p3 répond-elle ? oui
serveur d'API remis : de nouveau joignable 35 s plus tard
```

Plus de capitainerie : `kubectl` est refusé, aucun pod ne peut être créé,
déplacé ni réparé. Mais **la boutique répond toujours** : les navires
continuent de naviguer sans la capitainerie. Une panne du control plane gèle
le cluster dans son dernier état ; elle n'arrête pas les applications. C'est
pourquoi un control plane de production est réparti sur plusieurs machines :
pour garder la main, pas pour garder le trafic.

## Exercice

1. Lancer [`demo.sh`](demo.sh) sur le labo, et comparer avec
   [`resultats.txt`](resultats.txt). Les temps changeront un peu.
2. Pendant l'étape 2, dans un second terminal : `kubectl describe pod p2 -n
   demo-parcours`. Que dit la ligne `Node:` ? Y a-t-il des événements ?
3. Arrêter le gestionnaire de contrôleurs (`kube-controller-manager.yaml`),
   puis supprimer un pod d'un Deployment. Est-il recréé ? Et quand on remet le
   fichier ? (Remettre le fichier à la fin.)

## Ce qu'il faut retenir du chapitre

- **Un cluster, c'est un control plane qui décide et des nœuds qui
  exécutent.** Serveur d'API, etcd, planificateur et contrôleurs d'un côté ;
  kubelet, containerd et kube-proxy de l'autre.
- **Tout passe par le serveur d'API, et lui seul touche à etcd.** `kubectl`,
  les contrôleurs et les kubelets ne s'appellent jamais entre eux ; ils
  observent l'état et y écrivent leurs décisions.
- **etcd est la mémoire du cluster.** Tout ce qui existe y est rangé : il se
  sauvegarde et se protège.
- **Chaque symptôme pointe vers une pièce.** `Pending` sans nœud : le
  planificateur ; `NotReady` : le kubelet ; « connection refused » : le
  serveur d'API.
- **Les applications survivent au control plane.** Sans lui, plus rien ne
  change ; ce qui tournait continue de tourner.
