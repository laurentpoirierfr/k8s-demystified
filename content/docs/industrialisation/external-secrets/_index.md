---
title: "V.5 Secrets externes avec External Secrets Operator"
bookCollapseSection: true
weight: 5
---

# Chapitre V.5 — Secrets externes avec External Secrets Operator

Depuis le chapitre III.1, chaque manifeste de la boutique porte son mot de
passe en clair, avec une promesse : « à sortir de git : chapitre V.5 ». Le
voici. Les secrets restent dans un **coffre**, ici le Vault du labo, et un
opérateur, **External Secrets Operator** (ESO), les recopie en Secrets
Kubernetes. Le chapitre suit une rotation, et compare ESO aux outils de
Vault lui-même.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)) : Vault y tourne sur la
machine `storage`, Vault Secrets Operator y est installé, et
[`eso.sh`](eso.sh) y installe ESO 2.15 par sa charte Helm.

## Le fil rouge : le mot de passe de PostgreSQL

| Situation | Ce qu'il faut savoir |
|---|---|
| Le mot de passe est dans git | coffre, SecretStore, ExternalSecret |
| Comment ESO entre-t-il dans Vault ? | méthode `kubernetes`, rôle, compte de service |
| Le mot de passe doit changer | versions dans Vault, `refreshInterval`, redémarrage, la base |
| Une autre équipe veut le lire | le rôle de Vault, lié à un espace de noms |
| ESO, VSO, injecteur ou CSI ? | qui fait quoi, et pour quel cas |
| Ne plus avoir de mot de passe à faire tourner | secrets dynamiques, moteur database, `VaultDynamicSecret`, bail |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Le mot de passe en clair dans le livre | 14 fichiers suivis par git |
| Secret créé après l'ExternalSecret | 1 s |
| La boutique, sans Secret dans ses manifestes | prête, `/produits` en 200 |
| Le mot de passe change dans Vault | le Secret suit en 9 à 15 s |
| Pods en place, sans redémarrage | ancien mot de passe, toujours accepté |
| Nouvelle copie, base inchangée | refusée : `password authentication failed` |
| Autre espace de noms, même rôle | `namespace not authorized` |
| Le même secret, par ESO et par VSO | même empreinte ; rotation suivie en 12 à 15 s |
| Identifiants dynamiques, 4 min de trafic | 6 utilisateurs, 6 redémarrages, 1 069 réponses en 200 |
| Ancien mot de passe administrateur, après `rotate-root` | refusé : seul Vault le connaît |
| Tous les baux révoqués | utilisateurs supprimés, connexions coupées ; 34 à 36 s d'erreurs |

## Plan du chapitre

1. [Le secret hors de git](coffre/) : Vault, SecretStore, ExternalSecret.
2. [La rotation](rotation/) : ce qui suit, et ce qui ne suit pas.
3. [Qui lit quoi, et quel outil](acces/) : la frontière de Vault, et ESO
   face aux outils de Vault.
4. [Des identifiants à durée de vie](dynamique/) : le moteur database de
   Vault, un utilisateur PostgreSQL par minute, et le bouton rouge.
