---
title: "V.8.2 La boucle de réconciliation"
weight: 2
---

# V.8.2 La boucle de réconciliation

## Comparer, puis rapprocher

Un contrôleur ne suit pas une liste d'ordres (« crée », « modifie »,
« supprime ») : il compare. À chaque réveil, il lit l'**état voulu** (la
Boutique), regarde l'**état réel** (les objets de la grappe), et fait ce
qu'il faut pour rapprocher le second du premier. C'est ce que font déjà
les contrôleurs de Kubernetes (un Deployment et ses ReplicaSets, un
ReplicaSet et ses pods), Argo CD ou Flux : le même motif, appelé
**réconciliation**.

![La boucle de réconciliation : le serveur d'API réveille l'opérateur, qui lit la Boutique et rapproche le ConfigMap, le Deployment et le Service](boucle.svg)

Le serveur d'API prévient l'opérateur de chaque changement (`watch`) :
d'une Boutique, ou d'un objet qu'elle possède. L'opérateur met la Boutique
concernée dans une **file d'attente** (jamais deux fois, jamais deux
réconciliations de la même Boutique en même temps), puis appelle
`Reconcile`. Toute la mécanique (les `watch`, le cache, la file, les
nouvelles tentatives) est fournie par la bibliothèque
[controller-runtime](https://github.com/kubernetes-sigs/controller-runtime) ;
il reste à écrire `Reconcile` ([`boutique.go`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/exemples/operateur/internal/controleur/boutique.go)) :

```go
func (r *BoutiqueReconciler) Reconcile(ctx context.Context,
	req ctrl.Request) (ctrl.Result, error) {
	// 1. L'état voulu.
	var b boutiquev1.Boutique
	if err := r.Get(ctx, req.NamespacedName, &b); err != nil {
		return ctrl.Result{}, client.IgnoreNotFound(err)
	}
	// … (le finaliseur : page suivante)

	// 2. à 4. Le ConfigMap, le Deployment et le Service.
	d := &appsv1.Deployment{ObjectMeta: metav1.ObjectMeta{
		Name: b.Name, Namespace: b.Namespace}}
	_, err := r.rapproche(ctx, &b, d, func() {
		decritDeploiement(&b, cm.Name, d)
	})
	if err != nil {
		return ctrl.Result{}, fmt.Errorf("deployment : %w", err)
	}
	// …

	// 5. L'état constaté, dans le statut.
	b.Status.CopiesPretes = d.Status.ReadyReplicas
	meta.SetStatusCondition(&b.Status.Conditions, pret)
	return ctrl.Result{}, r.Status().Update(ctx, &b)
}
```

`rapproche` appelle `controllerutil.CreateOrUpdate` : lire l'objet, le
créer s'il manque, sinon appliquer la description de l'opérateur et ne
l'écrire **que s'il a changé**. C'est ce qui rend `Reconcile`
**idempotente** : appelée dix fois de suite, elle fait la même chose
qu'une seule. Elle n'a pas besoin de savoir pourquoi elle est appelée :
création, dérive, redémarrage de l'opérateur, tout passe par le même
chemin. Le détail du code (le Scheme, le gestionnaire, les tests avec
`envtest`) est dans le livre [Go Demystified, chapitre
V.16](https://laurentpoirierfr.github.io/golang-demystified/docs/approfondissements/kubernetes/).

> [!WARNING]
> Un piège de l'idempotence : décrire l'objet **en entier**, valeurs par
> défaut comprises. Si l'opérateur écrit une sonde sans `timeoutSeconds`,
> le serveur ajoute `timeoutSeconds: 1`, l'opérateur voit une différence
> et réécrit, à chaque réveil : une boucle sans fin d'écritures. L'opérateur
> de la boutique écrit donc ces valeurs, et modifie le conteneur existant
> champ par champ au lieu de le remplacer. Le test
> ([`boutique_test.go`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/exemples/operateur/internal/controleur/boutique_test.go))
> vérifie qu'un second passage ne réécrit rien.

## La démonstration

Le script [`demo.sh`](demo.sh) déploie l'opérateur (deux copies, image
`ghcr.io/laurentpoirierfr/boutique-operateur:0.1.0`, construite par
GitHub Actions comme celle de la boutique), puis la Boutique de la page
précédente, dans le **labo complet**. Sortie complète :
[`resultats.txt`](resultats.txt).

```text
== 1. Déployer l'opérateur
$ kubectl apply -f config/rbac/ -f config/deploiement/
clusterrole.rbac.authorization.k8s.io/boutique-operateur created
namespace/boutique-operateur created
serviceaccount/boutique-operateur created
clusterrolebinding.rbac.authorization.k8s.io/boutique-operateur created
deployment.apps/boutique-operateur created
$ kubectl -n boutique-operateur get pods
NAME                                  READY   STATUS    RESTARTS   AGE
boutique-operateur-6979599cc5-9vm9x   1/1     Running   0          1s
boutique-operateur-6979599cc5-sph5r   1/1     Running   0          1s
$ kubectl apply -f config/exemples/boutique.yaml
boutique.demystified.laurentpoirierfr.github.io/boutique created
  Boutique prête en 7 s
$ kubectl -n boutique get boutiques
NAME       COPIES   PRÊTES   IMAGE                                     ÂGE
boutique   2        2        ghcr.io/laurentpoirierfr/boutique:0.5.0   6s
  les objets créés :
  configmap/boutique-reglages 6s
  deployment.apps/boutique 6s
  service/boutique 6s
  le journal de l'opérateur :
  ConfigMap boutique-reglages : created
  Deployment boutique : created
  Service boutique : created
$ kubectl -n boutique exec client -- curl -s boutique/produits/1
{"id":1,"nom":"Moulin à café","prix_centimes":4990,"stock":3}
```

Sept secondes après `kubectl apply`, la boutique répond : l'opérateur a
créé trois objets, et la colonne `PRÊTES` se remplit. Personne n'a écrit
de Deployment : il est décrit une fois pour toutes dans le code de
l'opérateur, avec les sondes et les ressources du chapitre III.5.

```text
== 2. Défaire la dérive
$ kubectl -n boutique scale deployment/boutique --replicas=5
deployment.apps/boutique scaled
  replicas revenu à 2 en 78 ms
$ kubectl -n boutique delete service boutique
service "boutique" deleted from boutique namespace
  Service recréé en 109 ms
  le journal de l'opérateur :
  Deployment boutique : updated
  Service boutique : created
```

La dérive est défaite en **une fraction de seconde** : 78 ms pour les
copies, 109 ms pour le Service supprimé. Pas d'intervalle à attendre comme
chez Flux (une minute, chapitre V.7) : l'opérateur possède ces objets, et
le serveur d'API le réveille au moindre changement. Le revers : on ne
change plus rien à la main ; le nombre de copies se change dans la
Boutique (ou dans git, si un outil GitOps déploie la Boutique).

```text
== 3. Changer un réglage
$ kubectl -n boutique patch boutique boutique --type=merge -p \
    '{"spec":{"reglages":{"LOG_LEVEL":"debug"}}}'
boutique.demystified.laurentpoirierfr.github.io/boutique patched
  empreinte des réglages : 7a967e71a9a53a5a → 4bf5eb77105d76a0
$ kubectl -n boutique get replicasets -l app.kubernetes.io/name=boutique
NAME                  DESIRED   CURRENT   READY   AGE
boutique-78b6d6f959   2         2         2       13s
boutique-7dbbff586    0         0         0       22s
```

Un réglage de la Boutique change le ConfigMap ; l'opérateur écrit aussi
une **empreinte** des réglages dans le modèle de pod, et un modèle changé
remplace les pods (nouveau ReplicaSet) : ce que l'annexe G faisait avec
Reloader, l'opérateur le fait seul, parce qu'il sait quels pods lisent
quel ConfigMap.

```text
== 4. Le statut et les événements
$ kubectl -n boutique get boutique boutique -o jsonpath='{.status}' | \
    python3 -m json.tool --no-ensure-ascii
{
    "conditions": [
        {
            "lastTransitionTime": "2026-12-15T17:48:12Z",
            "message": "2 copie(s) prête(s) sur 2",
            "observedGeneration": 2,
            "reason": "CopiesPretes",
            "status": "True",
            "type": "Pret"
        }
    ],
    "copiesPretes": 2
}
$ kubectl -n boutique get events --field-selector \
    involvedObject.kind=Boutique --sort-by=.firstTimestamp -o \
    custom-columns=RAISON:.reason,FOIS:.count,MESSAGE:.message
RAISON      FOIS   MESSAGE
Rapproche   1      ConfigMap boutique-reglages : created
Rapproche   1      Deployment boutique : created
Rapproche   2      Service boutique : created
Rapproche   2      Deployment boutique : updated
Rapproche   1      ConfigMap boutique-reglages : updated
```

Le **statut** est la réponse de l'opérateur : des `conditions` au format
standard de Kubernetes (le même que celui d'un Deployment ou d'un pod),
sur lesquelles `kubectl wait --for=condition=Pret` attend, comme le fait
la démonstration. `observedGeneration` dit quelle version de la Boutique
a été vue : 2, celle d'après le changement de réglage. Les **événements**
racontent ce que l'opérateur a fait (`FOIS` : Kubernetes regroupe les
événements identiques).
