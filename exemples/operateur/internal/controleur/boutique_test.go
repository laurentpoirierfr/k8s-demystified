package controleur

import (
	"context"
	"testing"

	appsv1 "k8s.io/api/apps/v1"
	corev1 "k8s.io/api/core/v1"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/runtime"
	"k8s.io/apimachinery/pkg/types"
	clientgoscheme "k8s.io/client-go/kubernetes/scheme"
	"k8s.io/client-go/tools/record"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/client/fake"

	boutiquev1 "github.com/laurentpoirierfr/k8s-demystified/exemples/operateur/api/v1alpha1"
)

// TestReconcile : une Boutique donne un ConfigMap, un Deployment et un
// Service ; un second passage ne change rien ; des réglages changés changent
// l'empreinte du modèle de pod.
func TestReconcile(t *testing.T) {
	ctx := context.Background()
	scheme := runtime.NewScheme()
	_ = clientgoscheme.AddToScheme(scheme)
	_ = boutiquev1.AddToScheme(scheme)
	b := &boutiquev1.Boutique{
		ObjectMeta: metav1.ObjectMeta{Name: "boutique", Namespace: "test"},
		Spec: boutiquev1.BoutiqueSpec{
			Image: "ghcr.io/laurentpoirierfr/boutique:0.5.0", Copies: 2,
			Base:     boutiquev1.Base{Hote: "postgres", Utilisateur: "postgres", Secret: "postgres"},
			Reglages: map[string]string{"LOG_LEVEL": "info"},
		},
	}
	c := fake.NewClientBuilder().WithScheme(scheme).WithObjects(b).
		WithStatusSubresource(&boutiquev1.Boutique{}).Build()
	r := &BoutiqueReconciler{Client: c, Scheme: scheme, Evenements: record.NewFakeRecorder(100)}
	req := ctrl.Request{NamespacedName: types.NamespacedName{Name: "boutique", Namespace: "test"}}

	if _, err := r.Reconcile(ctx, req); err != nil {
		t.Fatal(err)
	}
	var d appsv1.Deployment
	if err := c.Get(ctx, req.NamespacedName, &d); err != nil {
		t.Fatal(err)
	}
	if *d.Spec.Replicas != 2 || d.Spec.Template.Spec.Containers[0].Image != b.Spec.Image {
		t.Fatalf("deployment inattendu : %d copies, image %s", *d.Spec.Replicas, d.Spec.Template.Spec.Containers[0].Image)
	}
	if len(d.OwnerReferences) != 1 || d.OwnerReferences[0].Kind != "Boutique" {
		t.Fatalf("propriétaire inattendu : %v", d.OwnerReferences)
	}
	var s corev1.Service
	if err := c.Get(ctx, req.NamespacedName, &s); err != nil {
		t.Fatal(err)
	}
	var cm corev1.ConfigMap
	if err := c.Get(ctx, types.NamespacedName{Name: "boutique-reglages", Namespace: "test"}, &cm); err != nil {
		t.Fatal(err)
	}
	var lue boutiquev1.Boutique
	_ = c.Get(ctx, req.NamespacedName, &lue)
	if len(lue.Finalizers) != 1 || len(lue.Status.Conditions) != 1 {
		t.Fatalf("finaliseur %v, conditions %v", lue.Finalizers, lue.Status.Conditions)
	}

	// second passage : rien ne change
	version := d.ResourceVersion
	if _, err := r.Reconcile(ctx, req); err != nil {
		t.Fatal(err)
	}
	_ = c.Get(ctx, req.NamespacedName, &d)
	if d.ResourceVersion != version {
		t.Fatalf("second passage : deployment réécrit (%s → %s)", version, d.ResourceVersion)
	}

	// réglages changés : nouvelle empreinte
	avant := d.Spec.Template.Annotations[AnnotationEmpreinte]
	_ = c.Get(ctx, req.NamespacedName, &lue)
	lue.Spec.Reglages["LOG_LEVEL"] = "debug"
	if err := c.Update(ctx, &lue); err != nil {
		t.Fatal(err)
	}
	if _, err := r.Reconcile(ctx, req); err != nil {
		t.Fatal(err)
	}
	_ = c.Get(ctx, req.NamespacedName, &d)
	if d.Spec.Template.Annotations[AnnotationEmpreinte] == avant {
		t.Fatal("réglages changés, empreinte inchangée")
	}
}
