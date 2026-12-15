// Package operateur : l'opérateur de la boutique (chapitre V.8 du livre
// K8s Demystified). Les directives ci-dessous génèrent les méthodes DeepCopy
// des types de l'API, la définition de la ressource (CRD) et le rôle RBAC.
// Le détail du code Go est dans le livre Go Demystified, chapitre V.16.
package operateur

//go:generate go tool controller-gen object paths=./api/...
//go:generate go tool controller-gen crd paths=./api/... output:crd:artifacts:config=config/crd
//go:generate go tool controller-gen rbac:roleName=boutique-operateur paths=./internal/... output:rbac:artifacts:config=config/rbac
