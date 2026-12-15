// Package controleur : la boucle de réconciliation de la ressource Boutique.
// Elle rapproche l'état réel (un ConfigMap, un Deployment, un Service) de
// l'état voulu (la Boutique), à chaque changement de l'un ou de l'autre.
package controleur

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"slices"
	"time"

	appsv1 "k8s.io/api/apps/v1"
	corev1 "k8s.io/api/core/v1"
	apierrors "k8s.io/apimachinery/pkg/api/errors"
	"k8s.io/apimachinery/pkg/api/meta"
	"k8s.io/apimachinery/pkg/api/resource"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/runtime"
	"k8s.io/apimachinery/pkg/util/intstr"
	"k8s.io/client-go/tools/record"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/client"
	"sigs.k8s.io/controller-runtime/pkg/controller/controllerutil"
	"sigs.k8s.io/controller-runtime/pkg/log"

	boutiquev1 "github.com/laurentpoirierfr/k8s-demystified/exemples/operateur/api/v1alpha1"
)

const (
	// ConditionPret : la condition qui dit si la boutique sert.
	ConditionPret = "Pret"
	// Finaliseur : tant qu'il est posé, Kubernetes ne supprime pas la
	// Boutique ; l'opérateur le retire après son ménage.
	Finaliseur = "demystified.laurentpoirierfr.github.io/menage"
	// AnnotationEmpreinte : l'empreinte des réglages, dans le modèle de pod ;
	// des réglages changés redémarrent les pods (annexe G).
	AnnotationEmpreinte = "demystified.laurentpoirierfr.github.io/empreinte-reglages"
)

// BoutiqueReconciler réconcilie les Boutiques.
type BoutiqueReconciler struct {
	client.Client
	Scheme     *runtime.Scheme
	Evenements record.EventRecorder
}

// Les droits de l'opérateur, dont controller-gen tire le rôle RBAC.
//
// +kubebuilder:rbac:groups=demystified.laurentpoirierfr.github.io,resources=boutiques,verbs=get;list;watch;update;patch
// +kubebuilder:rbac:groups=demystified.laurentpoirierfr.github.io,resources=boutiques/status,verbs=get;update;patch
// +kubebuilder:rbac:groups=demystified.laurentpoirierfr.github.io,resources=boutiques/finalizers,verbs=update
// +kubebuilder:rbac:groups=apps,resources=deployments,verbs=get;list;watch;create;update;patch
// +kubebuilder:rbac:groups="",resources=services;configmaps,verbs=get;list;watch;create;update;patch
// +kubebuilder:rbac:groups="",resources=events,verbs=create;patch
// +kubebuilder:rbac:groups=coordination.k8s.io,resources=leases,verbs=get;list;watch;create;update;patch;delete

// Reconcile est appelée à chaque changement d'une Boutique ou d'un objet
// qu'elle possède. Elle est idempotente : dix appels de suite font la même
// chose qu'un seul.
func (r *BoutiqueReconciler) Reconcile(ctx context.Context, req ctrl.Request) (ctrl.Result, error) {
	journal := log.FromContext(ctx)

	// 1. L'état voulu.
	var b boutiquev1.Boutique
	if err := r.Get(ctx, req.NamespacedName, &b); err != nil {
		return ctrl.Result{}, client.IgnoreNotFound(err)
	}

	// 2. Suppression demandée : le ménage, puis retirer le finaliseur. Les
	// objets possédés (ownerReferences) sont supprimés par Kubernetes.
	if !b.DeletionTimestamp.IsZero() {
		if controllerutil.ContainsFinalizer(&b, Finaliseur) {
			journal.Info("ménage avant suppression")
			r.Evenements.Event(&b, corev1.EventTypeNormal, "Menage",
				"boutique supprimée : ses objets suivent (ownerReferences)")
			controllerutil.RemoveFinalizer(&b, Finaliseur)
			if err := r.Update(ctx, &b); err != nil {
				return ctrl.Result{}, err
			}
		}
		return ctrl.Result{}, nil
	}
	if controllerutil.AddFinalizer(&b, Finaliseur) {
		if err := r.Update(ctx, &b); err != nil {
			return ctrl.Result{}, err
		}
	}

	// 3. Le ConfigMap des réglages.
	cm := &corev1.ConfigMap{ObjectMeta: metav1.ObjectMeta{Name: b.Name + "-reglages", Namespace: b.Namespace}}
	if _, err := r.rapproche(ctx, &b, cm, func() { cm.Data = b.Spec.Reglages }); err != nil {
		return ctrl.Result{}, fmt.Errorf("configmap : %w", err)
	}

	// 4. Le Deployment.
	d := &appsv1.Deployment{ObjectMeta: metav1.ObjectMeta{Name: b.Name, Namespace: b.Namespace}}
	if _, err := r.rapproche(ctx, &b, d, func() { decritDeploiement(&b, cm.Name, d) }); err != nil {
		return ctrl.Result{}, fmt.Errorf("deployment : %w", err)
	}

	// 5. Le Service.
	s := &corev1.Service{ObjectMeta: metav1.ObjectMeta{Name: b.Name, Namespace: b.Namespace}}
	if _, err := r.rapproche(ctx, &b, s, func() { decritService(&b, s) }); err != nil {
		return ctrl.Result{}, fmt.Errorf("service : %w", err)
	}

	// 6. L'état constaté, dans le statut.
	b.Status.CopiesPretes = d.Status.ReadyReplicas
	pret := metav1.Condition{
		Type: ConditionPret, Status: metav1.ConditionFalse, Reason: "Demarrage",
		Message:            fmt.Sprintf("%d copie(s) prête(s) sur %d", d.Status.ReadyReplicas, b.Spec.Copies),
		ObservedGeneration: b.Generation,
	}
	if d.Status.ReadyReplicas >= b.Spec.Copies {
		pret.Status, pret.Reason = metav1.ConditionTrue, "CopiesPretes"
	}
	meta.SetStatusCondition(&b.Status.Conditions, pret)
	if err := r.Status().Update(ctx, &b); err != nil {
		if apierrors.IsConflict(err) { // lue entre-temps dans une autre version
			return ctrl.Result{RequeueAfter: time.Second}, nil
		}
		return ctrl.Result{}, fmt.Errorf("statut : %w", err)
	}
	return ctrl.Result{}, nil
}

// rapproche crée ou met à jour un objet possédé par la Boutique, et le dit
// dans le journal et les événements quand il a changé.
func (r *BoutiqueReconciler) rapproche(ctx context.Context, b *boutiquev1.Boutique, obj client.Object, decrit func()) (controllerutil.OperationResult, error) {
	op, err := controllerutil.CreateOrUpdate(ctx, r.Client, obj, func() error {
		decrit()
		// La Boutique devient propriétaire : supprimer l'une supprime
		// l'autre, et tout changement de l'objet réveille la boucle.
		return controllerutil.SetControllerReference(b, obj, r.Scheme)
	})
	if err == nil && op != controllerutil.OperationResultNone {
		genre := fmt.Sprintf("%T", obj)[4:] // *v1.Deployment → Deployment
		log.FromContext(ctx).Info("objet rapproché", "genre", genre, "nom", obj.GetName(), "operation", op)
		r.Evenements.Eventf(b, corev1.EventTypeNormal, "Rapproche", "%s %s : %s", genre, obj.GetName(), op)
	}
	return op, err
}

func etiquettes(b *boutiquev1.Boutique) map[string]string {
	return map[string]string{"app.kubernetes.io/name": "boutique", "app.kubernetes.io/instance": b.Name}
}

// empreinte : une empreinte stable des réglages.
func empreinte(reglages map[string]string) string {
	cles := make([]string, 0, len(reglages))
	for k := range reglages {
		cles = append(cles, k)
	}
	slices.Sort(cles)
	h := sha256.New()
	for _, k := range cles {
		fmt.Fprintf(h, "%s=%s\n", k, reglages[k])
	}
	return hex.EncodeToString(h.Sum(nil))[:16]
}

// decritDeploiement : la boutique du chapitre III.5, ses sondes et ses
// ressources, écrite une fois pour toutes dans l'opérateur. Seuls les champs
// gérés ici sont modifiés ; ceux que Kubernetes ajoute sont gardés.
func decritDeploiement(b *boutiquev1.Boutique, configMap string, d *appsv1.Deployment) {
	copies := b.Spec.Copies
	d.Spec.Replicas = &copies
	d.Spec.Selector = &metav1.LabelSelector{MatchLabels: etiquettes(b)}
	d.Spec.Template.Labels = etiquettes(b)
	// une seule clé : les annotations ajoutées par d'autres (kubectl rollout
	// restart, Reloader) restent
	if d.Spec.Template.Annotations == nil {
		d.Spec.Template.Annotations = map[string]string{}
	}
	d.Spec.Template.Annotations[AnnotationEmpreinte] = empreinte(b.Spec.Reglages)
	// Les valeurs par défaut que Kubernetes ajouterait sont écrites ici : sans
	// elles, chaque passage verrait une différence et réécrirait l'objet.
	sonde := func(chemin string, periode, echecs int32) *corev1.Probe {
		return &corev1.Probe{
			ProbeHandler: corev1.ProbeHandler{HTTPGet: &corev1.HTTPGetAction{
				Path: chemin, Port: intstr.FromString("http"), Scheme: corev1.URISchemeHTTP,
			}},
			PeriodSeconds: periode, FailureThreshold: echecs, TimeoutSeconds: 1, SuccessThreshold: 1,
		}
	}
	// le conteneur existant est modifié champ par champ, pas remplacé : ses
	// autres valeurs par défaut restent
	if len(d.Spec.Template.Spec.Containers) != 1 {
		d.Spec.Template.Spec.Containers = []corev1.Container{{}}
	}
	c := &d.Spec.Template.Spec.Containers[0]
	c.Name = "boutique"
	c.Image = b.Spec.Image
	c.Env = []corev1.EnvVar{
		{Name: "PGHOST", Value: b.Spec.Base.Hote},
		{Name: "PGUSER", Value: b.Spec.Base.Utilisateur},
		{Name: "PGPASSWORD", ValueFrom: &corev1.EnvVarSource{SecretKeyRef: &corev1.SecretKeySelector{
			LocalObjectReference: corev1.LocalObjectReference{Name: b.Spec.Base.Secret}, Key: "password",
		}}},
	}
	c.EnvFrom = []corev1.EnvFromSource{{ConfigMapRef: &corev1.ConfigMapEnvSource{
		LocalObjectReference: corev1.LocalObjectReference{Name: configMap},
	}}}
	c.Ports = []corev1.ContainerPort{{Name: "http", ContainerPort: 8080, Protocol: corev1.ProtocolTCP}}
	c.Resources = corev1.ResourceRequirements{
		Requests: corev1.ResourceList{corev1.ResourceCPU: resource.MustParse("100m"), corev1.ResourceMemory: resource.MustParse("64Mi")},
		Limits:   corev1.ResourceList{corev1.ResourceCPU: resource.MustParse("1"), corev1.ResourceMemory: resource.MustParse("128Mi")},
	}
	c.StartupProbe = sonde("/healthz", 5, 30)
	c.LivenessProbe = sonde("/healthz", 5, 3)
	c.ReadinessProbe = sonde("/readyz", 5, 1)
}

func decritService(b *boutiquev1.Boutique, s *corev1.Service) {
	s.Spec.Selector = etiquettes(b)
	s.Spec.Ports = []corev1.ServicePort{{Name: "http", Port: 80, TargetPort: intstr.FromString("http"), Protocol: corev1.ProtocolTCP}}
}

// SetupWithManager : la Boutique, et les objets qu'elle possède.
func (r *BoutiqueReconciler) SetupWithManager(mgr ctrl.Manager) error {
	return ctrl.NewControllerManagedBy(mgr).
		For(&boutiquev1.Boutique{}).
		Owns(&corev1.ConfigMap{}).
		Owns(&appsv1.Deployment{}).
		Owns(&corev1.Service{}).
		Complete(r)
}
