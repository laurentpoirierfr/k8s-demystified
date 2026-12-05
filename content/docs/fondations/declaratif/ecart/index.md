---
title: "II.2.3 Kubernetes corrige l'écart"
weight: 3
---

# II.2.3 Kubernetes corrige l'écart

## Voir l'écart avant de l'effacer

`kubectl apply` envoie le fichier ; **`kubectl diff`** montre d'abord ce
qu'`apply` changerait, sans rien changer. Il compare le fichier à ce que le
cluster contient, et affiche l'écart comme un `diff` de code. C'est le réflexe
à prendre avant tout `apply` sur un cluster partagé.

## La démonstration

Le script [`demo.sh`](demo.sh) applique [`boutique.yaml`](../manifeste/boutique.yaml),
puis provoque des écarts. Sortie complète : [`resultats.txt`](resultats.txt).

**kubectl diff, avant apply** :

```text
fichier identique au cluster :
  aucun écart (code de sortie 0)
fichier modifié (LOG_LEVEL ajouté) :
  +        - name: LOG_LEVEL
  +          value: DEBUG
```

Un fichier identique au cluster ne produit rien, et `kubectl diff` rend le
code 0 : un script peut ainsi vérifier qu'un cluster correspond à ses
fichiers. Une modification du fichier apparaît ligne par ligne, avant d'être
appliquée.

**La dérive** : quelqu'un passe la boutique à 5 copies, à la main.

```text
à la main : kubectl scale --replicas=5 → 5 demandées, 5 prêtes
kubectl diff -f boutique.yaml :
  -  replicas: 5
  +  replicas: 2
  apply : deployment.apps/boutique configured
après apply : 2 demandées, 2 prêtes
```

Kubernetes n'a rien corrigé de lui-même : pour lui, 5 copies **est** l'état
voulu, puisque c'est ce que dit désormais la `spec`. Le cluster a **dérivé**
de son fichier (*drift*). `kubectl diff` le montre ; `apply` le corrige.

**Deux boucles** : on supprime un pod, puis le Deployment entier.

```text
pod supprimé : 2 demandées, 2 prêtes 5 s plus tard
Deployment supprimé : 20 s plus tard, il est absent, avec 0 pod(s)
  apply : deployment.apps/boutique created
après apply : 2 demandées, 2 prêtes
```

Le pod supprimé est revenu seul : la `spec` du Deployment demande 2 copies,
et son contrôleur corrige l'écart. Le Deployment supprimé, lui, n'est pas
revenu : il n'y a plus de `spec`, donc plus de consigne. Seul un nouvel
`apply` l'a recréé.

## Les deux boucles

![Deux boucles : les contrôleurs ramènent sans cesse les pods à la spec du cluster ; seul un nouvel apply ramène la spec au fichier](deux-boucles.svg)

| Boucle | Ce qu'elle compare | Qui la fait tourner | Quand |
|---|---|---|---|
| Interne | les pods et la `spec` du cluster | les contrôleurs de Kubernetes | en permanence |
| Externe | la `spec` du cluster et le fichier | `kubectl apply`, lancé par quelqu'un | seulement quand on y pense |

La boucle interne est le thermostat de la [page II.2.1](../imperatif/) : rien à
faire, elle ne s'arrête jamais. La boucle externe, elle, dépend d'un humain.
Tant que personne ne relance `apply`, une modification à la main reste en
place, et le fichier ment. C'est exactement ce que règle le **GitOps** du
chapitre V.3 : Argo CD fait tourner la boucle externe en permanence, en
comparant le cluster au dépôt git, et corrige ou signale chaque dérive. Le
fichier devient alors vraiment la seule source de vérité.

> [!WARNING]
> Une correction faite à la main sur un cluster (`kubectl edit`, `scale`,
> `set image`) sera effacée au prochain `apply` du fichier, souvent par
> quelqu'un qui ne savait pas, si le fichier décrit ce champ. Et s'il ne le
> décrit pas, c'est pire : l'ajout reste, invisible dans le fichier (le
> [chapitre II.4](../../deployments/mise-a-jour/) en a fait les frais). Toute
> modification durable passe par le fichier, puis par `apply`.

> [!NOTE]
> Pour savoir quels champs viennent du fichier, `apply` garde une trace de ce
> qu'il a envoyé (l'annotation `kubectl.kubernetes.io/last-applied-configuration`).
> Un champ retiré du fichier est ainsi retiré du cluster au prochain `apply`,
> sans toucher aux champs que Kubernetes a ajoutés lui-même. La variante
> `kubectl apply --server-side` confie ce calcul au serveur d'API, qui retient
> qui gère chaque champ.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Appliquer le fichier, puis changer l'image à la main :
   `kubectl -n boutique set image deployment/boutique boutique=…/boutique:dev`.
   Que montre `kubectl diff -f boutique.yaml` ? Que deviennent les pods ?
3. Retirer du fichier la variable `PGDATABASE`, puis lancer `kubectl diff`.
   La ligne retirée apparaît-elle ? Que fait `apply` ?

## Ce qu'il faut retenir du chapitre

- **On décrit l'état voulu, pas les actions pour y arriver.** Un manifeste dit
  « 2 copies de cette image » ; Kubernetes calcule le chemin depuis l'état
  actuel.
- **`apply` est idempotent.** Le même fichier, rejoué, ne change rien ; sur un
  cluster modifié, il ne corrige que l'écart.
- **Un manifeste, c'est `apiVersion`, `kind`, `metadata` et `spec` ;
  Kubernetes y ajoute `status`.** `generation` et `observedGeneration` disent
  si la consigne a été lue, `status` si elle est atteinte.
- **`kubectl diff` avant `apply`.** Il montre la dérive comme le changement
  à venir, et rend 0 quand le cluster est conforme au fichier.
- **Deux boucles : les contrôleurs défendent la `spec`, personne ne défend le
  fichier.** Une modification à la main tient jusqu'au prochain `apply` ; le
  GitOps (V.3) referme la boucle externe.
