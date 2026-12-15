---
title: "V.6.2 Un dépôt, deux environnements"
weight: 2
---

# V.6.2 Un dépôt, deux environnements

## Une Application par environnement

Le helmfile du chapitre V.2 décrit la recette et la production ; on
choisissait par `helmfile -e`. Avec le plugin, l'environnement devient une
variable de l'Application : une Application par environnement, sur le même
dépôt et le même dossier. La production ne diffère de la recette que par
trois lignes ([`application-production.yaml`](../application-production.yaml)).

## La démonstration

Le script [`demo.sh`](demo.sh) crée les deux Applications dans le **labo
complet**, change les valeurs de la recette par un commit, puis provoque une
dérive à la main. Sortie complète : [`resultats.txt`](resultats.txt).

**Deux Applications sur le même helmfile** :

```text
== 1. Deux Applications sur le même helmfile
  <   name: boutique-recette
  >   name: boutique-production
  <           value: recette
  >           value: production
  <     namespace: boutique-recette
  >     namespace: boutique-production
  synchronisées et saines 135 s après leur création
  recette : boutique 1, boutique-postgres 1, vitrine-podinfo 1
  production : boutique 3, boutique-postgres 1, vitrine-podinfo 2
```

Chaque Application applique les valeurs de son environnement : trois copies
de la boutique et deux de la vitrine en production, une de chaque en
recette. Ce sont les fichiers `environnements/*.yaml` du chapitre V.2, et
les `values-*.yaml` du chapitre V.1, sans rien changer.

**Un commit ne change que la recette** :

```text
== 2. Un commit ne change que la recette
$ git show --stat HEAD
  bd04ae5 Recette : deux copies de la vitrine
  helmfile/environnements/recette.yaml | 2 +-
  1 file changed, 1 insertion(+), 1 deletion(-)
  les deux Applications sur bd04ae5, 15 s après le push
  recette : boutique 1, boutique-postgres 1, vitrine-podinfo 2
  production : boutique 3, boutique-postgres 1, vitrine-podinfo 2
  recette : dernière synchronisation sur bd04ae5
  production : dernière synchronisation sur 22462c3
```

Les deux Applications suivent le même commit, et le plugin rend les deux
environnements à nouveau. Mais seul le rendu de la recette a changé : la
recette s'est synchronisée sur `bd04ae5`, la production est restée sur sa
dernière synchronisation, faute de différence à appliquer. Argo CD compare
des **manifestes rendus**, pas des fichiers : un commit qui ne touche pas le
rendu d'un environnement ne le touche pas.

**Une dérive à la main, dans la recette** :

```text
== 3. Une dérive à la main, dans la recette
$ kubectl -n boutique-recette scale deployment vitrine-podinfo --replicas=5
  remise à 2 copies par selfHeal, 1 s plus tard
  dernière opération : automatique, successfully synced (all tasks run)
```

C'est ce que helmfile seul ne faisait pas : au chapitre V.2.2, une copie
ajoutée à la main passait inaperçue de `helmfile diff`, et `helmfile apply`
ne la corrigeait pas. Ici, `selfHeal` la défait en une seconde. On garde le
helmfile pour **décrire**, et Argo CD pour **tenir** l'état.

> [!TIP]
> Avec beaucoup d'environnements ou de clusters, un **ApplicationSet**
> génère ces Applications : un gabarit, et une liste d'environnements (ou
> de clusters) où l'appliquer. La variable du plugin devient un paramètre du
> gabarit.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Changer le bandeau de la vitrine en production. Quelle Application se
   synchronise ?
3. Écrire un ApplicationSet avec un générateur `list` (recette,
   production) qui remplace les deux Applications.
