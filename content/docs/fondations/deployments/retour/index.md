---
title: "II.4.3 Revenir en arrière"
weight: 3
---

# II.4.3 Revenir en arrière

## L'historique d'un Deployment

Chaque version du modèle de pod est une **révision** : un ReplicaSet gardé à
zéro copie, prêt à resservir. `revisionHistoryLimit` fixe combien on en garde
(5 dans le manifeste). `kubectl rollout history` les liste, avec leur raison
si l'on a pris soin de la noter dans l'annotation
`kubernetes.io/change-cause` du Deployment.

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique en 0.1.0, la passe en
0.2.0, puis se trompe d'image et revient en arrière. Sortie complète :
[`resultats.txt`](resultats.txt). Il dure environ 2 minutes.

**L'historique** :

```text
  1         installation 0.1.0
  2         passage en 0.2.0
```

**Une image qui n'existe pas** (`boutique:9.9.9`, une faute de frappe) :

```text
  Progressing=False (ProgressDeadlineExceeded)
  boutique-576f689456-5x84r      boutique:0.2.0   en marche
  boutique-576f689456-pnpdp      boutique:0.2.0   en marche
  boutique-576f689456-smdx4      boutique:0.2.0   en marche
  boutique-576f689456-zfs7r      boutique:0.2.0   en marche
  boutique-5849b58599-8f6d8      boutique:9.9.9   en attente (ImagePullBackOff)
le service, pendant ce temps :
  20 appels : 20 réponses 200 ; copies prêtes : 4
```

![Une mise à jour vers une image inexistante reste bloquée sans casser le service ; rollout undo rejoue la révision 2 sous le numéro 4](blocage.svg)

La nouvelle copie ne peut pas démarrer : son image n'existe pas. Comme elle
n'est jamais prête, et que `maxUnavailable: 0` interdit de retirer une copie
saine, **les quatre copies 0.2.0 continuent de servir** : 20 appels sur 20. La
mise à jour ne casse rien ; elle reste bloquée. Au bout de
`progressDeadlineSeconds` (60 s), le Deployment le dit : condition
`Progressing=False`, raison `ProgressDeadlineExceeded`. C'est ce qu'un outil de
déploiement surveille pour déclarer l'échec (chapitre V.3), et `kubectl rollout
status` rend alors un code d'erreur.

**Le retour arrière** :

```text
Warning: resource deployments/boutique was previously managed with 'kubectl
apply'. Rolling back will not update the
kubectl.kubernetes.io/last-applied-configuration annotation, which may cause
unexpected behavior on future 'kubectl apply' operations. Consider using
'kubectl apply' with your previous configuration file instead.
après rollout undo :
  image : boutique:0.2.0
  1         installation 0.1.0
  3         passage en 9.9.9 (erreur de frappe)
  4         passage en 0.2.0
  20 appels : 20 réponses 200 ; copies prêtes : 4
```

`rollout undo` remet le modèle de la révision précédente : la copie fautive
disparaît, et la révision 2 est rejouée sous le numéro 4. Un retour arrière
n'est qu'une nouvelle mise à jour, vers un modèle connu ; `--to-revision=1`
reviendrait directement à la 0.1.0.

L'avertissement rappelle le [chapitre II.2](../../declaratif/ecart/) : le
Deployment a été installé par `kubectl apply`, et `rollout undo` vient de le
modifier **sans toucher au fichier**. Ici, toutes les mises à jour ont été
faites à la main (`kubectl set image`) : le fichier dit toujours `0.1.0`, et
le prochain `apply` ramènerait la boutique en 0.1.0 sans prévenir. En pratique,
on change l'image **dans le fichier**, puis on l'applique ; `rollout undo` sert
à **réparer vite**, et l'on reporte ensuite dans le fichier la version qui doit
tourner, puisque c'est lui qui fait foi.

> [!TIP]
> Toujours `maxUnavailable: 0` (ou petit) et une sonde de disponibilité : une
> mauvaise version reste alors coincée sur une seule copie, sans dommage,
> au lieu de remplacer tout le service par des copies qui ne démarrent pas.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Recommencer avec `maxUnavailable: 2` dans le manifeste. Combien de copies
   saines restent pendant le blocage ? Que répondent les 20 appels ?
3. Revenir directement à la première révision avec
   `kubectl rollout undo deployment/boutique --to-revision=1`. Quelle image
   tourne ensuite, et quel numéro prend cette révision ?

## Ce qu'il faut retenir du chapitre

- **Un Deployment gère des ReplicaSets, un par version du modèle de pod ; ils
  gèrent les pods.** Passer à l'échelle ne crée pas de version ; changer le
  modèle, si.
- **La mise à jour progressive remplace les copies une à une.** `maxSurge` et
  `maxUnavailable` en fixent le rythme ; la sonde de disponibilité dit quand
  une nouvelle copie peut recevoir du trafic.
- **Une copie qui s'arrête doit servir encore un moment.** Le temps que tous
  les nœuds cessent de lui envoyer des requêtes : la sonde seule laisse passer
  des erreurs, 5 s d'arrêt propre n'en ont laissé aucune sur quatre passages.
- **Une mauvaise version reste bloquée sans casser le service.** Avec
  `maxUnavailable: 0` et une sonde, la copie fautive ne remplace rien ;
  `progressDeadlineSeconds` déclare l'échec.
- **`rollout undo` répare vite, le fichier fait foi.** Le retour arrière est une
  nouvelle révision ; il faut ensuite mettre le manifeste à jour, sinon le
  prochain `apply` défait la réparation.
