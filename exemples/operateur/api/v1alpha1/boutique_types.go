package v1alpha1

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// BoutiqueSpec : ce que l'on veut. Les marqueurs +kubebuilder deviennent le
// schéma OpenAPI de la CRD : le serveur d'API valide chaque Boutique avant
// même que l'opérateur ne la voie.
type BoutiqueSpec struct {
	// Image de la boutique.
	// +kubebuilder:default="ghcr.io/laurentpoirierfr/boutique:0.5.0"
	// +optional
	Image string `json:"image,omitempty"`

	// Copies : le nombre de pods de la boutique.
	// +kubebuilder:validation:Minimum=1
	// +kubebuilder:validation:Maximum=10
	// +kubebuilder:default=2
	// +optional
	Copies int32 `json:"copies,omitempty"`

	// Base : où trouver PostgreSQL.
	Base Base `json:"base"`

	// Reglages : des variables d'environnement de la boutique (DELAI_ARRET,
	// LOG_LEVEL…), rangées dans un ConfigMap géré par l'opérateur.
	// +optional
	Reglages map[string]string `json:"reglages,omitempty"`
}

// Base : la connexion à PostgreSQL.
type Base struct {
	// Hote : le nom du Service de PostgreSQL.
	// +kubebuilder:validation:MinLength=1
	Hote string `json:"hote"`

	// Utilisateur PostgreSQL.
	// +kubebuilder:default=postgres
	// +optional
	Utilisateur string `json:"utilisateur,omitempty"`

	// Secret : le nom du Secret qui contient le mot de passe (clé password).
	// +kubebuilder:validation:MinLength=1
	Secret string `json:"secret"`
}

// BoutiqueStatus : ce que l'opérateur a constaté. Seul l'opérateur l'écrit,
// par la sous-ressource status.
type BoutiqueStatus struct {
	// CopiesPretes : les pods prêts à recevoir du trafic.
	CopiesPretes int32 `json:"copiesPretes,omitempty"`

	// Conditions : l'état de la Boutique (Pret), au format standard.
	// +listType=map
	// +listMapKey=type
	// +optional
	Conditions []metav1.Condition `json:"conditions,omitempty"`
}

// Boutique : une boutique et sa configuration, décrites dans le vocabulaire
// de l'application. L'opérateur en fait un ConfigMap, un Deployment et un
// Service.
//
// +kubebuilder:object:root=true
// +kubebuilder:subresource:status
// +kubebuilder:resource:shortName=btq
// +kubebuilder:printcolumn:name="Copies",type=integer,JSONPath=`.spec.copies`
// +kubebuilder:printcolumn:name="Prêtes",type=integer,JSONPath=`.status.copiesPretes`
// +kubebuilder:printcolumn:name="Image",type=string,JSONPath=`.spec.image`
// +kubebuilder:printcolumn:name="Âge",type=date,JSONPath=`.metadata.creationTimestamp`
type Boutique struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   BoutiqueSpec   `json:"spec"`
	Status BoutiqueStatus `json:"status,omitempty"`
}

// BoutiqueList : une liste de Boutiques.
//
// +kubebuilder:object:root=true
type BoutiqueList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []Boutique `json:"items"`
}

func init() {
	SchemeBuilder.Register(&Boutique{}, &BoutiqueList{})
}
