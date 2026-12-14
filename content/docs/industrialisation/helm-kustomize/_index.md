---
title: "V.1 Helm et Kustomize"
bookCollapseSection: true
weight: 1
---

# Chapitre V.1 — Helm et Kustomize

Jusqu'ici, chaque chapitre appliquait ses manifestes à la main, et dans un
seul environnement. La partie V industrialise : la boutique doit tourner
en recette et en production, avec ce qui les distingue et rien d'autre, et
s'installer comme n'importe quel outil, par un paquet versionné. Ce
chapitre présente les deux façons de faire : **Kustomize**, qui décline des
manifestes, et **Helm**, qui les paquète.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), avec Helm 4.3 sur le
poste, et le Kustomize intégré à `kubectl`.

## Le fil rouge : la boutique en recette et en production

| Situation | Ce qu'il faut savoir |
|---|---|
| Une seule base, deux environnements | Kustomize : base, déclinaisons, patches |
| Une valeur de configuration change | ConfigMap générée, `checksum/config` |
| Installer la boutique comme un paquet | Helm : chart, gabarits, valeurs, release |
| La nouvelle valeur casse tout | `helm history`, `helm rollback` |
| Quelle version tourne vraiment ? | `version`, `appVersion`, et le tag de l'image |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Recette et production, rendues | 8 objets ; elles diffèrent par l'espace de noms, les copies, l'image, la mémoire, le journal |
| `LOG_LEVEL` changé (Kustomize) | nouvelle ConfigMap, nouveau nom ; le pod repart ; l'ancienne reste |
| `--set logLevel=WARN` (Helm) | révision 2, le pod repart (`checksum/config`) |
| `helm rollback boutique 1` | révision 3, `LOG_LEVEL` revenu à `DEBUG` |
| Les révisions | trois Secrets `sh.helm.release.v1…` ; la troisième fait 12 Ko, décodée |
| Tag forcé à 0.3.0 | `helm list` et l'étiquette : 0.4.0 ; l'image et la boutique : 0.3.0 |
| `helm package --app-version 0.3.0` | tout le monde d'accord : 0.3.0 |

## Plan du chapitre

1. [Kustomize : une base, des déclinaisons](kustomize/) : déclinaisons,
   patches, ConfigMap générée.
2. [Helm : un chart pour la boutique](helm/) : gabarits, valeurs, release,
   révisions.
3. [`version` et `appVersion`](versions/) : ce que dit `helm list`, ce qui
   tourne, et Helm ou Kustomize.
