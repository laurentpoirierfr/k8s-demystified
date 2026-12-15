// Package v1alpha1 décrit la ressource Boutique, version v1alpha1.
// +kubebuilder:object:generate=true
// +groupName=demystified.laurentpoirierfr.github.io
package v1alpha1

import (
	"k8s.io/apimachinery/pkg/runtime/schema"
	"sigs.k8s.io/controller-runtime/pkg/scheme"
)

var (
	// GroupVersion : le groupe et la version de l'API de la boutique. Le
	// groupe est un nom de domaine que l'on possède, pour ne jamais entrer en
	// collision avec celui d'un autre.
	GroupVersion = schema.GroupVersion{Group: "demystified.laurentpoirierfr.github.io", Version: "v1alpha1"}

	// SchemeBuilder enregistre les types de ce paquet dans un Scheme.
	SchemeBuilder = &scheme.Builder{GroupVersion: GroupVersion}

	// AddToScheme ajoute les types de ce paquet à un Scheme.
	AddToScheme = SchemeBuilder.AddToScheme
)
