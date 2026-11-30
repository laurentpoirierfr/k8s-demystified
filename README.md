# k8s demystified

Kubernetes expliqué aux collègues qui n'en ont jamais fait, du pourquoi au
comment : un livre en ligne en cinq parties, avec un exercice pratique par
chapitre.

- Livre en ligne : <https://laurentpoirierfr.github.io/k8s-demystified/>
- Livre en PDF : <https://laurentpoirierfr.github.io/k8s-demystified/k8s-demystified.pdf>

## Plan

| Partie | Contenu |
|---|---|
| I. Comprendre le pourquoi | des serveurs aux conteneurs, Docker, l'orchestration |
| II. Les fondations | architecture d'un cluster, modèle déclaratif, Pod, Deployments, Services |
| III. Faire tourner une vraie application | ConfigMaps et Secrets, stockage, Ingress, sondes, ressources et HPA |
| IV. Exploiter au quotidien | kubectl, débogage, observabilité, namespaces et RBAC |
| V. Industrialiser | Helm et Kustomize, Helmfile, CI/CD et GitOps, cloud managé ou on-premise |
| Annexes | glossaire, aide-mémoire kubectl, labo local, pièges classiques |

Le fil rouge est l'API de la boutique en ligne et sa base PostgreSQL,
déployées et enrichies de chapitre en chapitre. Le suivi de la rédaction est
dans [`TODO.md`](TODO.md).

## Construire

Prérequis : [Hugo](https://gohugo.io/) extended et Go (le thème
[Hugo Book](https://github.com/alex-shpak/hugo-book) est un module Hugo).

```bash
hugo server                                  # http://localhost:1313/k8s-demystified/
pdf/construit.sh public/k8s-demystified.pdf  # le livre en PDF (Docker ou Podman)
```

Le site et le PDF sont publiés sur GitHub Pages à chaque fusion dans `main`
(`.github/workflows/pages.yml`).

## Organisation

```
content/docs/<partie>/<chapitre>/   un chapitre : _index.md et trois pages
exemples/                           application fil rouge et programmes des exercices
static/couverture.svg               couverture du site et du PDF
archives/                           anciennes notes, à reprendre dans les chapitres
TODO.md                             suivi de la rédaction (non publié)
```

Développement en git flow : une branche `feature/<chapitre>` par chapitre,
`main` ne reçoit que des versions.

## Licence

Le texte, les schémas, le site et le PDF sont sous licence
[CC BY-NC-ND 4.0](https://creativecommons.org/licenses/by-nc-nd/4.0/deed.fr) ;
le code (exemples, scripts, manifestes, chaîne de construction) sous licence
MIT. Détails dans [`LICENSE.md`](LICENSE.md).
