---
title: "E.3 Ce qui diffère"
weight: 3
---

# E.3 Ce qui diffère

## Conforme ne veut pas dire identique

Les tests de conformité vérifient ce que l'API **doit** faire. Ils ne
disent rien des réglages par défaut, des performances, de la tenue en
production, ni de ce qui est facultatif dans le contrat. Le script
[`demo.sh`](demo.sh) cherche ces différences, sur rusternetes tel que la
VM le lance (mode tout-en-un, réglages par défaut). Sortie complète :
[`resultats.txt`](resultats.txt).

## Ce que kubectl affiche

```text
== 1. Ce que kubectl affiche
labo complet :
$ kubectl --kubeconfig ~/.kube/config-k8s-lab get nodes | head -2
NAME           STATUS   ROLES           AGE   VERSION
controlplane   Ready    control-plane   10d   v1.37.3
rusternetes :
$ kubectl get nodes
NAME     AGE
node-1   22m
$ kubectl get deploy -n boutique
NAME       AGE
boutique   6s
postgres   6s
$ kubectl get deploy -n boutique -o \
    custom-columns=NOM:.metadata.name,PRÊTES:.status.readyReplicas
NOM        PRÊTES
boutique   2
postgres   1
```

`kubectl` n'invente pas ses colonnes : il demande au serveur d'API une
**table** (format `Table` de `meta.k8s.io`), et l'affiche. Le serveur de
référence remplit STATUS, ROLES, VERSION pour un nœud, READY et
UP-TO-DATE pour un Deployment ; celui de rusternetes ne donne que NAME et
AGE (pour les pods, il remplit READY, STATUS, RESTARTS). Les données sont
là : `custom-columns` les lit dans l'objet. Une fonction facultative du
contrat, pas une erreur.

## La sécurité par défaut

```text
== 2. La sécurité par défaut
$ kubectl auth can-i delete secrets -n boutique \
    --as=system:serviceaccount:boutique:default
yes
  sans aucune identité, GET /api/v1/secrets : 6 Secrets
  jeton de ServiceAccount d’un pod : JWT, signé en ES256
```

En mode tout-en-un, rusternetes démarre **sans authentification**
(`--skip-auth`, vrai par défaut) : n'importe qui sur le réseau lit tous
les Secrets, et RBAC n'est pas appliqué ; le compte `default` d'un pod
peut supprimer les Secrets de son espace de noms. Les jetons que reçoivent
les pods sont pourtant de vrais jetons signés (ES256) : c'est la
vérification qui est coupée, pas leur émission. C'est un choix pour le
développement, documenté ; c'est aussi pourquoi la VM n'est joignable que
sur le réseau privé de VirtualBox. Kubernetes, lui, refuse par défaut
(chapitre [IV.4](../../../exploitation/securite/)).

## Une NetworkPolicy « tout refuser »

```text
== 3. Une NetworkPolicy « tout refuser »
$ kubectl apply -f refuse-tout.yaml
networkpolicy.networking.k8s.io/refuse-tout created
$ kubectl exec -n boutique client -- curl -s -m 5 -o /dev/null -w \
    '%{http_code}\n' boutique/produits
000
command terminated with exit code 28
  (dans le labo complet, chapitre IV.4 : la requête expire)
```

La requête expire : rusternetes **applique** la NetworkPolicy, comme Calico
dans le labo complet. Ce n'est pas acquis : Kubernetes ne fait pas
respecter les NetworkPolicies lui-même, c'est le travail du plugin réseau.
L'API accepte l'objet partout ; avec un réseau qui l'ignore (flannel seul,
par exemple), il ne se passe rien, sans erreur. On pouvait s'attendre à ce cas
ici ; la démonstration dit le contraire.

## Les sondes, une copie bloquée

Comme au chapitre [III.4](../../../application/sondes/), une copie de la
boutique est bloquée par `/panne` : elle ne répond plus, ni à ses clients
ni à ses sondes.

```text
== 4. Les sondes, une copie bloquée
$ kubectl exec -n boutique client -- curl -s -X POST 172.18.0.3:8080/panne
{"panne":"plus aucune réponse"}

  120 s plus tard (sonde liveness : 3 échecs de 5 s) :
  prête : false, redémarrages : 0
  adresse 172.18.0.3 : prête=false
  adresse 172.18.0.2 : prête=true
```

La sonde **readiness** fait son travail : la copie est marquée non prête,
et le Service ne lui envoie plus rien. La sonde **liveness**, elle, ne
relance pas le conteneur : dans le labo complet, il redémarre en une
quinzaine de secondes ; ici, il reste bloqué, sans redémarrage, au moins
cinq minutes (vu pendant la rédaction). Une différence de comportement
que l'API ne montre pas : l'objet est le même, seul le kubelet diffère.

## Deux pods de même nom

Pendant la rédaction, une autre différence est apparue. La démonstration
supprimait l'espace de noms `boutique` et le recréait aussitôt : le
nouveau pod `client` s'est arrêté tout seul (`Succeeded`). Le journal de
rusternetes le dit :

```
Pod boutique/client terminating — stopping containers
Found orphaned pod client - not in etcd, stopping and removing containers
```

Le kubelet de rusternetes nomme les conteneurs Docker d'après le seul nom
du pod (`client_client`, `client_pause`), sans l'espace de noms ; en
arrêtant l'ancien pod, après coup, il a arrêté le nouveau, de même nom.
Kubernetes identifie un pod par son UID, et ne confond jamais les deux.
Les scripts de l'annexe attendent donc 35 s après la suppression de
l'espace de noms.

## Ce que vaut la conformité

Le projet annonce 462 tests de conformité réussis sur 462, pour
Kubernetes 1.37.2, avec l'outil officiel (Hydrophone) et l'image de tests
non modifiée, sur un cluster de deux nœuds avec etcd et CRI-O, pas en mode
tout-en-un. Le livre ne l'a pas vérifié : la suite dure plus d'une heure
et demie, et demande ce cluster de deux nœuds. Ce qu'on a vu suffit au propos : la boutique, ses mises à
jour et sa console fonctionnent sur une implémentation écrite de zéro ; et
la sonde liveness rappelle qu'un test réussi en laboratoire ne couvre pas
tous les réglages.

Pour la production, la question n'est pas seulement « est-ce conforme ? » :
qui le maintient, à quelle vitesse les failles sont corrigées, combien
d'équipes l'ont fait tourner longtemps. Kubernetes et ses distributions
ont ces réponses ; un projet créé en mars 2026, pas encore.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Demander la table d'un Deployment au serveur, sans kubectl :
   `kubectl get --raw "/apis/apps/v1/namespaces/boutique/deployments" -v=8`
   montre l'en-tête `Accept` que kubectl envoie. Que répond chaque
   serveur ?
3. Relancer rusternetes avec `--skip-auth=false` (dans le service
   systemd de la VM). Que devient `kubectl get pods` ?

## Ce qu'il faut retenir de l'annexe

- **Kubernetes est une API, un contrat** ; les programmes de la CNCF en sont
  l'implémentation de référence, pas la seule (E.1).
- **Le même kubectl et les mêmes manifestes** font tourner la boutique sur
  rusternetes, sans changer un caractère (E.1).
- **Une console qui ne lit que l'API** montre le cluster tel que tout client
  peut le voir (E.2).
- **Conforme n'est pas identique** : colonnes, sécurité par défaut,
  NetworkPolicy dépendent de l'implémentation et de ses réglages ; la
  sonde liveness et les noms de conteneurs, de son kubelet (E.3).
- **La conformité ne dit rien de la maturité** : pour la production, une
  implémentation se juge aussi à qui la maintient (E.3).
