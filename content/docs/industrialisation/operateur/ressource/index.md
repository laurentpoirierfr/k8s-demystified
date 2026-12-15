---
title: "V.8.1 Une ressource à soi"
weight: 1
---

# V.8.1 Une ressource à soi

## Ce que Kubernetes ne sait pas

Pour Kubernetes, la boutique n'existe pas. Il connaît un Deployment, un
Service, un ConfigMap, un Secret : des mots à lui, que la Partie III a
assemblés à la main. Le chart Helm du chapitre V.1 les assemble par un
modèle ; mais une fois installés, ce sont toujours quatre objets sans lien
entre eux, et personne ne veille sur l'ensemble.

Un **opérateur** apprend à Kubernetes un mot de l'application. Il a deux
parties :

- une **CRD** (*CustomResourceDefinition*) : un nouveau type d'objet, ici
  `Boutique`, que le serveur d'API range dans etcd, valide et sert comme
  les autres (`kubectl get`, RBAC, `watch`) ;
- un **contrôleur** : un programme qui surveille les Boutiques et en tire
  les objets de Kubernetes, en permanence. C'est le sujet de la page
  suivante.

Le mot est déjà familier : Argo CD (`Application`), External Secrets
(`ExternalSecret`), Flux (`Kustomization`), cert-manager, l'opérateur de
Prometheus (`ServiceMonitor`) sont des opérateurs. Ce chapitre en écrit un,
en Go, pour la boutique.

## La Boutique, en Go

Le code est dans [`exemples/operateur`](https://github.com/laurentpoirierfr/k8s-demystified/tree/main/exemples/operateur).
Le type `Boutique` dit ce que l'on veut, dans le vocabulaire de
l'application ([`boutique_types.go`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/exemples/operateur/api/v1alpha1/boutique_types.go)) :

```go
type BoutiqueSpec struct {
	// +kubebuilder:default="ghcr.io/laurentpoirierfr/boutique:0.5.0"
	Image string `json:"image,omitempty"`

	// +kubebuilder:validation:Minimum=1
	// +kubebuilder:validation:Maximum=10
	// +kubebuilder:default=2
	Copies int32 `json:"copies,omitempty"`

	// hote, utilisateur, secret
	Base Base `json:"base"`
	// LOG_LEVEL… : dans un ConfigMap géré par l'opérateur
	Reglages map[string]string `json:"reglages,omitempty"`
}
```

Les commentaires `+kubebuilder` sont des **marqueurs** : `controller-gen`
(l'outil du projet Kubebuilder, lancé par `go generate`) les lit et écrit
la CRD, avec son schéma OpenAPI. Le développeur écrit des types Go ; le
YAML de la CRD (180 lignes) est généré, jamais écrit à la main.

Une Boutique, côté utilisateur ([`boutique.yaml`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/exemples/operateur/config/exemples/boutique.yaml)) :

```yaml
apiVersion: demystified.laurentpoirierfr.github.io/v1alpha1
kind: Boutique
metadata:
  name: boutique
  namespace: boutique
spec:
  copies: 2
  base:
    hote: postgres
    secret: postgres
  reglages:
    LOG_LEVEL: info
```

Quinze lignes, sans sonde, sans port, sans `resources` : l'opérateur sait
comment se déploie une boutique. Le **groupe**
(`demystified.laurentpoirierfr.github.io`) est un nom de domaine que l'on
possède, pour ne jamais entrer en collision avec la CRD d'un autre ; la
**version** `v1alpha1` prévient que le format peut encore changer.

## La démonstration

Le script [`demo.sh`](demo.sh) installe la CRD dans le **labo complet**,
essaie deux Boutiques fausses et une juste, sans contrôleur. Sortie
complète : [`resultats.txt`](resultats.txt).

```text
== 1. Installer la CRD
$ kubectl apply -f config/crd/ | fold -w 76
customresourcedefinition.apiextensions.k8s.io/boutiques.demystified.laurentp
oirierfr.github.io created
$ kubectl api-resources \
    --api-group=demystified.laurentpoirierfr.github.io | awk '{print $1, $2, \
    $4, $5}' | column -t
NAME       SHORTNAMES  NAMESPACED  KIND
boutiques  btq         true        Boutique
$ kubectl explain boutique.spec.base | sed -n '/^FIELDS/,$p' | cat -s
FIELDS:
  hote	<string> -required-
    Hote : le nom du Service de PostgreSQL.

  secret	<string> -required-
    Secret : le nom du Secret qui contient le mot de passe (clé password).

  utilisateur	<string>
    Utilisateur PostgreSQL.
```

Kubernetes connaît maintenant le mot, son nom court (`btq`) et sa
documentation : les commentaires du code Go sont devenus l'aide de
`kubectl explain`.

```text
== 2. Le serveur d'API valide
$ kubectl apply -f invalide.yaml 2>&1 | fold -s -w 76 | sed 's/ *$//'
Error from server (Invalid): error when creating "invalide.yaml":
Boutique.demystified.laurentpoirierfr.github.io "trop" is invalid:
spec.copies: Invalid value: 20: spec.copies in body should be less than or
equal to 10
Error from server (Invalid): error when creating "invalide.yaml":
Boutique.demystified.laurentpoirierfr.github.io "sans-secret" is invalid:
spec.base.secret: Required value
$ kubectl apply -f config/exemples/boutique.yaml
boutique.demystified.laurentpoirierfr.github.io/boutique created
$ kubectl -n boutique get boutique boutique -o yaml | sed -n \
    '/^spec:/,/^status/p'
spec:
  base:
    hote: postgres
    secret: postgres
    utilisateur: postgres
  copies: 2
  image: ghcr.io/laurentpoirierfr/boutique:0.5.0
  reglages:
    LOG_LEVEL: info
```

Le **serveur d'API** valide, avant tout opérateur : 20 copies dépassent le
maximum, une base sans Secret manque d'un champ requis. Les deux erreurs
viennent du schéma OpenAPI de la CRD, comme pour un Deployment mal écrit.
La Boutique juste est enregistrée avec ses **valeurs par défaut**
(`image`, `utilisateur`), écrites par le serveur, pas par l'opérateur.

```text
== 3. Et rien ne se passe
$ kubectl -n boutique get boutiques
NAME       COPIES   PRÊTES   IMAGE                                     ÂGE
boutique   2                 ghcr.io/laurentpoirierfr/boutique:0.5.0   10s
$ kubectl -n boutique get deployments,services
NAME                       READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/postgres   1/1     1            1           38s

NAME               TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)    AGE
service/postgres   ClusterIP   10.106.49.249   <none>        5432/TCP   38s
```

**Et rien ne se passe.** La Boutique est là, `kubectl get` la montre avec
ses colonnes (`+kubebuilder:printcolumn`), mais aucun Deployment n'apparaît
et la colonne `PRÊTES` reste vide. Une CRD seule n'est qu'une donnée de
plus dans etcd : il manque le programme qui la lit et agit. C'est la
boucle de réconciliation.

> [!NOTE]
> Une CRD s'applique à toute la grappe : l'installer demande les droits
> d'un administrateur, et la supprimer supprime toutes les Boutiques de
> tous les espaces de noms. C'est pourquoi un chart Helm d'opérateur range
> souvent ses CRD à part (dossier `crds/`, que `helm upgrade` ne touche
> pas).
