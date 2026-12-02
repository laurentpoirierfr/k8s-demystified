---
title: "II.3.1 Anatomie d'un pod"
weight: 1
---

# II.3.1 Anatomie d'un pod

## Un groupe de conteneurs qui vivent ensemble

Un **pod** regroupe un ou plusieurs conteneurs. La plupart des pods n'en ont
qu'un, comme ceux de la boutique jusqu'ici. Mais quand deux programmes doivent
vivre côte à côte (une application et un relais qui chiffre son trafic, ou qui
expédie ses journaux), on les met dans le même pod. Ils partagent alors :

- **le réseau** : une seule adresse IP, un seul nom de machine, et `localhost`
  en commun. Deux conteneurs d'un même pod ne peuvent donc pas écouter sur le
  même port ;
- **les volumes** déclarés dans le pod, que chaque conteneur monte où il veut ;
- **le nœud et le cycle de vie** : ils sont placés, démarrés et arrêtés
  ensemble.

Chacun garde en revanche **son image, ses fichiers et ses processus**. Dans
l'image du port, le pod est le conteneur maritime, et ses conteneurs logiciels
les caisses qu'on a voulu faire voyager ensemble.

![Un pod de trois conteneurs : une adresse IP et localhost communs, portés par le conteneur pause, et un volume emptyDir monté dans deux d'entre eux](pod.svg)

Le pod de la démonstration, [`pod.yaml`](pod.yaml), contient la boutique, un
`client` qui l'appelle toutes les 2 s par `localhost` et note ses réponses dans
un volume, et un `outil` qui lit ce volume :

```yaml
spec:
  volumes:
    - name: partage
      emptyDir: {}          # un dossier qui vit et meurt avec le pod
  containers:
    - name: boutique
      image: ghcr.io/laurentpoirierfr/boutique:0.1.0
    - name: client
      image: docker.io/curlimages/curl:8.17.0
      # curl -s http://localhost:8080/ >> /partage/reponses.log, en boucle
      volumeMounts:
        - name: partage
          mountPath: /partage
    - name: outil
      image: docker.io/library/alpine:3.22
      command: ["sleep", "3600"]
      volumeMounts:
        - name: partage
          mountPath: /partage
```

## La démonstration

Le script [`demo.sh`](demo.sh) applique ce pod dans le labo et l'observe de
l'intérieur, puis depuis le nœud. Sortie complète : [`resultats.txt`](resultats.txt).

**Une adresse, un nom** :

```text
IP du pod (kubectl)     : 10.244.1.72
IP vue par « outil »    : 10.244.1.72
nom vu par « outil »    : trois-conteneurs
nom vu par « boutique » : trois-conteneurs
```

**localhost commun**, et **un volume partagé** :

```text
$ curl http://localhost:8080/   (depuis le conteneur client)
  {"pod":"trois-conteneurs","service":"boutique","version":"0.1.0"}

écrit par « client », lu par « outil » dans /partage/reponses.log :
  lignes : 3
  dernière : {"pod":"trois-conteneurs","service":"boutique","version":"0.1.0"}
```

Le client joint la boutique comme si elle tournait sur la même machine, et
l'outil lit un fichier que le client a écrit : trois images différentes, un
seul réseau, un dossier commun. Le volume `emptyDir` est créé vide avec le pod
et disparaît avec lui ; le chapitre III.2 traitera des volumes qui survivent
aux pods.

**Sur le nœud**, le pod est un « bac à sable » (*sandbox*) qui contient ses
conteneurs :

```text
bac à sable du pod (crictl pods) : 41647a668e94…
conteneurs de ce bac à sable (crictl ps) :
  boutique   running
  client     running
  outil      running
le bac à sable est lui-même un conteneur, invisible dans crictl ps :
  image du bac à sable : registry.k8s.io/pause:3.10.2
```

Avant les trois conteneurs, le kubelet en a lancé un quatrième, le conteneur
**pause**. Il ne fait rien d'autre que dormir, mais c'est lui qui **porte le
réseau du pod** : les autres conteneurs rejoignent ses espaces de noms
(chapitre I.1). Si la boutique redémarre, le pod garde son adresse IP, parce
que le conteneur pause, lui, n'a pas bougé.

**Vu dans k9s**, les trois conteneurs du pod, leur image et leur état :

![k9s, vue des conteneurs du pod trois-conteneurs : boutique, client et outil, chacun avec son image, prêts et en marche](k9s-conteneurs.svg)

> [!TIP]
> [k9s](https://k9scli.io/) est une interface en mode texte pour Kubernetes :
> `k9s -n demo-pod`, puis Entrée sur un pod pour voir ses conteneurs, `l` pour
> leurs journaux, `d` pour la description, `:deploy` pour changer de type de
> ressource. Les captures de ce livre sont faites par
> [`tools/k9s-capture.sh`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/tools/k9s-capture.sh).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Ajouter un quatrième conteneur au pod, une seconde boutique, et appliquer.
   Que devient-il ? Pourquoi ? (Indice : un seul `localhost`.)
3. Supprimer le conteneur de la boutique sur le nœud
   (`minikube ssh -n …`, puis `sudo crictl stop <id>`). Le kubelet le
   relance-t-il ? L'adresse IP du pod change-t-elle ?

La [page suivante](../vie/) suit la vie d'un pod, du démarrage aux
redémarrages.
