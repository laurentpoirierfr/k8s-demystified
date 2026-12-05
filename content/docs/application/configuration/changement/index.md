---
title: "III.1.3 Changer la configuration sans surprise"
weight: 3
---

# III.1.3 Changer la configuration sans surprise

## Le problème

La [page III.1.1](../configmap/) l'a montré : modifier un ConfigMap ne
redémarre rien. Les variables gardent leur ancienne valeur, un fichier change
une minute plus tard sans prévenir. Résultat, en production, des pods qui
tournent avec une configuration différente de celle du cluster, ou deux
copies qui n'ont pas la même, selon leur date de démarrage. Et pas de retour
arrière : l'ancienne valeur est écrasée.

L'idée qui règle tout : **ne jamais modifier un ConfigMap, en créer un
nouveau**, avec un nouveau nom. Le Deployment qui cite ce nom change de modèle
de pod ; il fait alors ce qu'il sait faire, une mise à jour progressive
([chapitre II.4](../../../fondations/deployments/)).

![Modifier un ConfigMap ordinaire ne redémarre rien ; un ConfigMap au nom à empreinte change le modèle de pod et déclenche la mise à jour progressive](changement.svg)

**Kustomize**, intégré à `kubectl` (`kubectl apply -k`), le fait tout seul :
son générateur crée le ConfigMap, ajoute à son nom une **empreinte** de son
contenu, et réécrit toutes les références des Deployments. Le fichier
[`kustomization.yaml`](kustomization.yaml) de cette page :

```yaml
resources:
  - ../configmap
configMapGenerator:
  - name: boutique-config
    namespace: boutique
    literals:
      - PGHOST=postgres
      - PGUSER=postgres
      - DELAI_ARRET=5s
    files:
      - bandeau.txt
    options:
      immutable: true             # on ne le modifie plus : on en crée un autre
```

Il reprend la boutique de la page III.1.1 (le dossier `../configmap`, sans son
ConfigMap) et génère le ConfigMap à partir de valeurs et du fichier
[`bandeau.txt`](bandeau.txt). Le chapitre V.1 reviendra sur Kustomize.

## La démonstration

Le script [`demo.sh`](demo.sh) compare un ConfigMap ordinaire et un ConfigMap
généré, dans le labo complet. Sortie complète : [`resultats.txt`](resultats.txt).

**Un ConfigMap ordinaire** :

```text
ReplicaSets de la boutique : 1
DELAI_ARRET passé à 15s ; 20 s plus tard, ReplicaSets : 1
variable vue par la vitrine : 5s
```

Rien ne bouge : un seul ReplicaSet, et la vitrine voit toujours `5s`.

**Le ConfigMap généré par Kustomize** :

```text
  boutique-config-t2t7842mhb   immuable : oui
le Deployment de la boutique y fait référence :
  boutique-config-t2t7842mhb
essai de modification :
  The ConfigMap "boutique-config-t2t7842mhb" is invalid :
    data: Forbidden: field is immutable when `immutable` is set
```

Le nom porte l'empreinte du contenu, et le Deployment cite ce nom exact. Le
ConfigMap est **immuable** : le serveur d'API refuse de le modifier. Le
kubelet, qui le sait, cesse aussi de le surveiller ; sur un gros cluster, des
milliers de ConfigMaps immuables, ce sont autant de surveillances en moins.

**On change le bandeau** (`bandeau.txt` passe à 30 €), puis
`kubectl apply -k` :

```text
ReplicaSets de la boutique : 1 ; bandeau : Livraison offerte dès 50 €
mise à jour progressive terminée en 6 s ; ReplicaSets : 2
bandeau vu par la vitrine : Livraison offerte dès 30 €
les ConfigMaps :
  boutique-config-2d5f87gfdc   immuable : oui
  boutique-config-t2t7842mhb   immuable : oui
```

Nouveau contenu, nouvelle empreinte, nouveau nom : le modèle de pod a changé,
un second ReplicaSet apparaît et remplace les copies une à une. En 6 s, toutes
voient le nouveau bandeau, au lieu d'une minute et demie pour certaines et
jamais pour d'autres. L'ancien ConfigMap reste : les anciens pods s'en servent
jusqu'à leur arrêt, et `kubectl rollout undo` revient au modèle qui le cite.
Il faudra le supprimer un jour ; Argo CD sait le faire (*prune*, chapitre
V.3).

> [!TIP]
> Avec Helm, la pratique courante est autre : le chart calcule l'empreinte du
> ConfigMap et la pose en annotation du modèle de pod (`checksum/config`) ;
> elle change quand il change (chapitre V.1). L'important est le principe : **une
> configuration nouvelle, c'est une version nouvelle**, déployée comme une
> image nouvelle, avec son historique et son retour arrière.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Lancer `kubectl kustomize .` dans ce dossier, changer une seule lettre de
   `bandeau.txt`, et recommencer. Qu'est-ce qui change dans la sortie ?
3. Après la démonstration, revenir en arrière avec `kubectl rollout undo
   deployment/boutique`. Quel ConfigMap la boutique cite-t-elle ensuite ?

## Ce qu'il faut retenir du chapitre

- **La configuration ne va pas dans l'image.** Un ConfigMap la porte, un
  Secret porte ce qui est sensible ; la même image sert partout.
- **Un pod lancé ne voit presque rien des changements.** Les variables et les
  fichiers montés par `subPath` gardent leur valeur jusqu'au redémarrage ; un
  fichier monté change, mais une minute et plus après, sans prévenir.
- **Un Secret n'est pas un coffre-fort.** Base64 n'est pas un chiffrement ;
  créer un pod suffit pour lire les Secrets de son espace de noms ; etcd les
  garde en clair tant qu'on n'a pas activé le chiffrement au repos.
- **On ne modifie pas une configuration, on en crée une nouvelle.** Un nom à
  empreinte et un ConfigMap immuable transforment chaque changement en mise à
  jour progressive, avec son retour arrière.
- **Le mot de passe n'a toujours rien à faire dans git.** C'est la suite :
  External Secrets et Vault, au chapitre V.5.
