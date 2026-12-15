---
title: "F.2 Vérifier, dépanner, retirer"
weight: 2
---

# F.2 Vérifier, dépanner, retirer

## Où regarder

Un plugin échoue loin de celui qui le voit : l'erreur naît dans le
conteneur annexe, remonte au repo-server, puis à l'Application. Deux
endroits suffisent pour la lire :

- **l'Application** : `kubectl -n argocd get application NOM -o
  jsonpath='{.status.conditions}'`, ou la page de l'Application dans
  l'interface d'Argo CD ;
- **le journal du conteneur** : `kubectl -n argocd logs
  deploy/argocd-repo-server -c helmfile`, qui montre chaque commande lancée,
  et son résultat.

`labo/argocd-helmfile.sh etat` montre l'un et l'autre, et
`labo/argocd-helmfile.sh supprime` retire le plugin.

## La démonstration

Le script [`demo.sh`](demo.sh) reprend le dépôt et l'Application du chapitre
V.6, se trompe de nom de plugin, lit le journal, puis retire et remet le
plugin sous une Application en place. Sortie complète :
[`resultats.txt`](resultats.txt).

**Un nom de plugin qui n'existe pas** :

```text
== 1. Un nom de plugin qui n'existe pas
  spec.source.plugin.name : helmfil
  boutique-recette : , , révision 
    could not find cmp-server plugin with name "helmfil"
    dial unix …/plugins/helmfil.sock: connect: no such file or directory
```

Le repo-server cherche un socket au nom du plugin, et n'en trouve pas.
C'est la même erreur pour une faute de frappe dans l'Application, un plugin
absent, ou un conteneur qui n'a pas démarré : vérifier d'abord le nom, puis
`ls /home/argocd/cmp-server/plugins` dans le conteneur.

**Le bon nom, et le journal du plugin** :

```text
== 2. Le bon nom, et le journal du plugin
  boutique-recette : Synced, Healthy, révision def1bc1
    Generating manifests with deadline 59.764159043s from now
    sh -c "helmfile --environment "${ARGOCD_ENV_ENVIRONNEMENT:-recette}" temp…
    Plugin command successful
```

Le journal montre la commande exacte, lancée dans le dossier de
l'Application, et son issue : c'est là que l'on vérifie la variable
d'environnement reçue, ou le dossier où le plugin s'est placé.

**Le plugin retiré, puis remis** :

```text
== 3. Le plugin retiré, puis remis
  plugin helmfile retiré : argocd-repo-server
  boutique-recette, relue : Synced, Healthy, révision def1bc1
    could not find cmp-server plugin with name "helmfile"
    dial unix …/plugins/helmfile.sock: connect: no such file or directory
  toujours là : boutique 1/1
  toujours là : boutique-postgres 1/1
  toujours là : vitrine-podinfo 1/1
  plugin helmfile installé : helmfile argocd-repo-server
  5 s après la réinstallation : Synced, Healthy, révision def1bc1
```

Sans plugin, l'Application ne peut plus rendre son dépôt, mais **rien
n'est supprimé** : Argo CD ne touche pas au cluster quand il ne sait pas ce
que le dépôt demande. C'est ce qui arrive après une réinstallation d'Argo
CD qui efface le patch ; il suffit de relancer `labo/argocd-helmfile.sh
installe`, et l'Application se rétablit en quelques secondes.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Donner au conteneur une limite mémoire de 32 Mi, et synchroniser. Où
   lit-on l'erreur ?
3. Ajouter au plugin un `init` qui lance `helmfile deps`. Que change-t-il,
   et à quel prix à chaque rendu ?
