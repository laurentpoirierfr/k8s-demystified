# Boutique : l'API fil rouge

L'application déployée tout au long du livre : une petite API Go (catalogue et
commandes) et sa base PostgreSQL. Elle est écrite pour Kubernetes, et chaque
chapitre s'appuie sur l'un de ses comportements.

| Route | Rôle | Chapitre |
|---|---|---|
| `GET /` | version et nom du pod qui répond | II.4, II.5 (répartition entre répliques) |
| `GET /produits`, `GET /produits/{id}` | catalogue | II.3 et suivants |
| `POST /commandes` | `{"produit_id": 1, "quantite": 2}` ; 409 si le stock manque | III.2 (données persistantes) |
| `GET /healthz` | sonde liveness et startup : le processus est en état de servir | III.4 |
| `GET /readyz` | sonde readiness : prête, base joignable, pas en cours d'arrêt | III.4 |
| `GET /metrics` | métriques Prometheus | IV.3 |
| `POST /panne` | panne simulée : plus aucune requête ne reçoit de réponse ; seulement avec `PANNES_SIMULEES=oui` | III.4 sonde liveness |
| `GET /calcul?n=100000` | calcul simulé : `n` tours de SHA-256, durée mesurée ; seulement avec `PANNES_SIMULEES=oui` | III.5 limite de processeur, autoscaling |
| `POST /memoire?mo=10` | retient `mo` Mio de plus, jusqu'à l'arrêt ; seulement avec `PANNES_SIMULEES=oui` | III.5 limite de mémoire, OOMKilled |

## Configuration (variables d'environnement)

| Variable | Défaut | Rôle | Chapitre |
|---|---|---|---|
| `PGHOST`, `PGPORT`, `PGUSER`, `PGDATABASE` | — | connexion PostgreSQL (variables standard) | III.1 ConfigMap |
| `PGPASSWORD` | — | mot de passe PostgreSQL | III.1 Secret |
| `DATABASE_URL` | — | remplace les variables `PG*` si elle est fournie | |
| `PORT` | `8080` | port HTTP | |
| `LOG_LEVEL` | `INFO` | `DEBUG`, `INFO`, `WARN`, `ERROR` ; journal JSON sur la sortie standard | IV.3 |
| `DELAI_ARRET` | `5s` | après SIGTERM, temps pendant lequel l'API se dit « pas prête » avant de s'arrêter | II.4 |
| `DEMARRAGE_LENT` | `0` | démarrage lent simulé | III.4 sonde startup |
| `OTEL_EXPORTER_OTLP_ENDPOINT` | — | traces OpenTelemetry en OTLP sur HTTP (`http://otel-collector.monitoring:4318`) ; sans elle, pas de traces | IV.6 |
| `OTEL_TRACES_SAMPLER`, `OTEL_TRACES_SAMPLER_ARG` | `parentbased_always_on` | échantillonnage des traces (`parentbased_traceidratio`, `0.1`) | IV.6 |
| `OTEL_SERVICE_NAME` | `boutique` | nom du service dans les traces | IV.6 |
| `PANNES_SIMULEES` | — | `oui` ouvre `POST /panne`, `GET /calcul` et `POST /memoire` ; jamais en production | III.4, III.5 |

## Comportements utiles au livre

- **Démarrage** : le schéma (`schema.sql`, embarqué) est appliqué par chaque
  réplique, une à la fois grâce à un verrou consultatif PostgreSQL, en
  réessayant tant que la base ne répond pas. Le pod ne devient prêt qu'ensuite.
- **Base en panne** : `/readyz` répond 503 mais `/healthz` reste à 200. Le pod
  sort du Service sans être redémarré en boucle.
- **Arrêt** : sur SIGTERM, `/readyz` passe à 503, l'API sert encore
  `DELAI_ARRET`, puis termine les requêtes en cours.
- **Stock** : décrémenté et commande écrite dans la même transaction ; le stock
  ne passe jamais sous zéro, même avec plusieurs répliques.

## Construire et tester

```bash
go test ./...                                   # tests (base simulée)
podman build -t boutique:dev .                  # image distroless, non root
make labo-image labo-essai                      # depuis la racine : dans le labo
```

L'image est publiée par GitHub Actions sur `ghcr.io/laurentpoirierfr/boutique`
à chaque tag `boutique-vX.Y.Z` (`.github/workflows/boutique.yml`).
