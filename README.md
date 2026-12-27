# K8s Demystified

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

## Démonstrations

Chaque chapitre a une démonstration reproductible, dont la sortie est publiée
à côté du script (`resultats.txt`).

| Chapitre | Script | Ce qu'elle montre |
|---|---|---|
| I.1 | [`content/docs/pourquoi/serveurs-conteneurs/conteneurs/demo.sh`](content/docs/pourquoi/serveurs-conteneurs/conteneurs/demo.sh) | deux PostgreSQL côte à côte, noyau partagé, conteneur vu comme un processus de l'hôte, cgroups, taille des images, démarrage de la boutique |
| I.2.1 | [`content/docs/pourquoi/docker/image/demo.sh`](content/docs/pourquoi/docker/image/demo.sh) | couches de l'image, cache de construction, image à une ou deux étapes |
| I.2.2 | [`content/docs/pourquoi/docker/conteneur/demo.sh`](content/docs/pourquoi/docker/conteneur/demo.sh) | réseau, journaux, `exec`, états d'un conteneur, `stop` ou `kill` |
| I.2.3 | [`content/docs/pourquoi/docker/registre/demo.sh`](content/docs/pourquoi/docker/registre/demo.sh) | image publiée sur GHCR (index multi-architecture), registre local, tag mobile et empreinte |
| I.3.1 | [`content/docs/pourquoi/orchestration/probleme/demo.sh`](content/docs/pourquoi/orchestration/probleme/demo.sh) | `--restart=always` sur une machine, trois copies sans adresse commune |
| I.3.2 | [`content/docs/pourquoi/orchestration/orchestrateur/demo.sh`](content/docs/pourquoi/orchestration/orchestrateur/demo.sh) | dans le labo : placer, remplacer, passer à l'échelle, vider un nœud, Service, mise à jour et retour arrière |
| II.1.1 | [`content/docs/fondations/architecture/control-plane/demo.sh`](content/docs/fondations/architecture/control-plane/demo.sh) | composants du control plane, requête HTTP de kubectl, contenu d'etcd |
| II.1.2 | [`content/docs/fondations/architecture/noeuds/demo.sh`](content/docs/fondations/architecture/noeuds/demo.sh) | capacité d'un nœud, conteneurs vus par crictl, bail du nœud, règles de kube-proxy |
| II.1.3 | [`content/docs/fondations/architecture/parcours/demo.sh`](content/docs/fondations/architecture/parcours/demo.sh) | parcours d'un pod ; sans planificateur, sans kubelet, sans serveur d'API (arrête des composants du labo) |
| II.2.1 | [`content/docs/fondations/declaratif/imperatif/demo.sh`](content/docs/fondations/declaratif/imperatif/demo.sh) | `create` deux fois, `apply` deux fois, `apply` sur un cluster modifié à la main |
| II.2.2 | [`content/docs/fondations/declaratif/manifeste/demo.sh`](content/docs/fondations/declaratif/manifeste/demo.sh) | `kubectl explain`, `spec` et `status`, `generation`, étiquettes, champ refusé |
| II.2.3 | [`content/docs/fondations/declaratif/ecart/demo.sh`](content/docs/fondations/declaratif/ecart/demo.sh) | `kubectl diff`, dérive corrigée par `apply`, les deux boucles |
| II.3.1 | [`content/docs/fondations/pod/anatomie/demo.sh`](content/docs/fondations/pod/anatomie/demo.sh) | trois conteneurs dans un pod : réseau et volume partagés, conteneur `pause` |
| II.3.2 | [`content/docs/fondations/pod/vie/demo.sh`](content/docs/fondations/pod/vie/demo.sh) | conteneur d'initialisation, délai de redémarrage croissant, politiques de redémarrage |
| II.3.3 | [`content/docs/fondations/pod/a-la-main/demo.sh`](content/docs/fondations/pod/a-la-main/demo.sh) | un pod se modifie à peine ; pod nu perdu, pod de Deployment remplacé |
| II.4.1 | [`content/docs/fondations/deployments/chaine/demo.sh`](content/docs/fondations/deployments/chaine/demo.sh) | Deployment, ReplicaSet, pods : propriétaires, passage à l'échelle, ReplicaSet recréé |
| II.4.2 | [`content/docs/fondations/deployments/mise-a-jour/demo.sh`](content/docs/fondations/deployments/mise-a-jour/demo.sh) | mise à jour progressive sous trafic : erreurs sans précaution, avec la sonde seule, avec 5 s d'arrêt propre |
| II.4.3 | [`content/docs/fondations/deployments/retour/demo.sh`](content/docs/fondations/deployments/retour/demo.sh) | historique, mise à jour bloquée par une image inexistante, `rollout undo` |
| II.5.1 | [`content/docs/fondations/services/adresse/demo.sh`](content/docs/fondations/services/adresse/demo.sh) | Service : adresse stable, liste des pods (EndpointSlice), quarantaine, pods non prêts |
| II.5.2 | [`content/docs/fondations/services/dns/demo.sh`](content/docs/fondations/services/dns/demo.sh) | DNS du cluster : resolv.conf, noms d'un espace de noms à l'autre, Service sans tête, coût de `ndots:5` |
| II.5.3 | [`content/docs/fondations/services/kube-proxy/demo.sh`](content/docs/fondations/services/kube-proxy/demo.sh) | règles iptables d'un nœud, répartition, délai des règles quand un pod s'arrête, NodePort et LoadBalancer |
| III.1.1 | [`content/docs/application/configuration/configmap/demo.sh`](content/docs/application/configuration/configmap/demo.sh) | labo complet : ConfigMap en variables, en volume, par subPath ; délai de mise à jour d'un fichier monté |
| III.1.2 | [`content/docs/application/configuration/secret/demo.sh`](content/docs/application/configuration/secret/demo.sh) | labo complet et léger : base64, droits (get secrets, create pods), Secret en clair ou chiffré (KMS Vault) dans etcd |
| III.1.3 | [`content/docs/application/configuration/changement/demo.sh`](content/docs/application/configuration/changement/demo.sh) | labo complet : ConfigMap ordinaire, ConfigMap généré par Kustomize (empreinte, immuable), mise à jour progressive |
| III.2.1 | [`content/docs/application/stockage/volume/demo.sh`](content/docs/application/stockage/volume/demo.sh) | labo complet : PostgreSQL sans volume, emptyDir, PVC ; conteneur redémarré, pod recréé sur un autre nœud |
| III.2.2 | [`content/docs/application/stockage/pvc/demo.sh`](content/docs/application/stockage/pvc/demo.sh) | labo complet : provisionnement dynamique NFS, taille non imposée, reclaimPolicy Delete (archive) et Retain (récupération manuelle) |
| III.2.3 | [`content/docs/application/stockage/statefulset/demo.sh`](content/docs/application/stockage/statefulset/demo.sh) | labo complet : StatefulSet et Service sans tête, création ordonnée, réclamations gardées, sauvegarde par CronJob |
| III.3.1 | [`content/docs/application/ingress/controleur/demo.sh`](content/docs/application/ingress/controleur/demo.sh) | labo complet : Service LoadBalancer, Traefik et Ingress (nom, chemin), en-têtes X-Forwarded-* |
| III.3.2 | [`content/docs/application/ingress/https/demo.sh`](content/docs/application/ingress/https/demo.sh) | labo complet : certificat cert-manager, client avec ou sans l'autorité du labo, sans SNI, redirection HTTP vers HTTPS |
| III.3.3 | [`content/docs/application/ingress/gateway/demo.sh`](content/docs/application/ingress/gateway/demo.sh) | labo complet : Gateway API (GatewayClass, Gateway, HTTPRoute), route refusée, canari 90/10 |
| III.4.1 | [`content/docs/application/sondes/vie/demo.sh`](content/docs/application/sondes/vie/demo.sh) | labo complet : copie bloquée (POST /panne), sans puis avec sonde liveness |
| III.4.2 | [`content/docs/application/sondes/demarrage/demo.sh`](content/docs/application/sondes/demarrage/demo.sh) | labo complet : démarrage de 60 s, liveness seule (CrashLoopBackOff) puis sonde startup |
| III.4.3 | [`content/docs/application/sondes/piege/demo.sh`](content/docs/application/sondes/piege/demo.sh) | labo complet : base arrêtée 150 s, liveness sur /healthz ou sur /readyz, avec ou sans startup |
| III.5.1 | [`content/docs/application/ressources/requests/demo.sh`](content/docs/application/ressources/requests/demo.sh) | labo complet : ce que les nœuds offrent et ont promis, pod Pending, 20 copies de 500m |
| III.5.2 | [`content/docs/application/ressources/limits/demo.sh`](content/docs/application/ressources/limits/demo.sh) | labo complet : calcul sous trois limites de processeur, OOMKilled, classes de QoS |
| III.5.3 | [`content/docs/application/ressources/hpa/demo.sh`](content/docs/application/ressources/hpa/demo.sh) | labo complet : HorizontalPodAutoscaler sous la charge de trois clients, puis sans |
| III.6.1 | [`content/docs/application/volumes/fichiers/demo.sh`](content/docs/application/volumes/fichiers/demo.sh) | labo complet : couche d'écriture, readOnlyRootFilesystem, PostgreSQL et la boutique racine fermée |
| III.6.2 | [`content/docs/application/volumes/types/demo.sh`](content/docs/application/volumes/types/demo.sh) | labo complet : emptyDir en mémoire et OOMKilled, volume projeté et downward API, hostPath |
| III.6.3 | [`content/docs/application/volumes/acces/demo.sh`](content/docs/application/volumes/acces/demo.sh) | labo complet : runAsUser et fsGroup (Secret, NFS), ReadWriteOnce et ReadWriteOncePod |
| III.7.1 | [`content/docs/application/traefik/routes/demo.sh`](content/docs/application/traefik/routes/demo.sh) | labo complet : IngressRoute, en-têtes, basicAuth, rateLimit (429), API de Traefik |
| III.7.2 | [`content/docs/application/traefik/client/demo.sh`](content/docs/application/traefik/client/demo.sh) | labo complet : externalTrafficPolicy Cluster puis Local, X-Forwarded-For, ipAllowList |
| III.7.3 | [`content/docs/application/traefik/mtls/demo.sh`](content/docs/application/traefik/mtls/demo.sh) | labo complet : TLS mutuel, certificat client de cert-manager, refus sans certificat ou d'une autre autorité |
| IV.1.1 | [`content/docs/exploitation/kubectl/lire/demo.sh`](content/docs/exploitation/kubectl/lire/demo.sh) | labo complet : get, filtres, custom-columns, jsonpath, describe, events, explain ; le piège du tableau découpé |
| IV.1.2 | [`content/docs/exploitation/kubectl/modifier/demo.sh`](content/docs/exploitation/kubectl/modifier/demo.sh) | labo complet : scale puis apply, apply côté serveur et conflit, patch stratégique ou merge, rollout undo |
| IV.1.3 | [`content/docs/exploitation/kubectl/suivre/demo.sh`](content/docs/exploitation/kubectl/suivre/demo.sh) | labo complet : get -w pendant un déploiement, wait, logs -l --prefix, contextes du kubeconfig |
| IV.2.1 | [`content/docs/exploitation/debug/symptomes/demo.sh`](content/docs/exploitation/debug/symptomes/demo.sh) | labo complet : six pods cassés (image, plantage, processeur, Secret, mémoire, init), leurs STATUS et événements |
| IV.2.2 | [`content/docs/exploitation/debug/cause/demo.sh`](content/docs/exploitation/debug/cause/demo.sh) | labo complet : logs, dernier arrêt, conteneur d'init, CreateContainerError, boutique Running mais jamais prête |
| IV.2.3 | [`content/docs/exploitation/debug/dedans/demo.sh`](content/docs/exploitation/debug/dedans/demo.sh) | labo complet : kubectl debug, conteneur éphémère dans la boutique distroless, copie de pod, nœud |
| IV.3.1 | [`content/docs/exploitation/observabilite/journaux/demo.sh`](content/docs/exploitation/observabilite/journaux/demo.sh) | labo complet : Loki et LogQL, requêtes par code, journal d'un pod supprimé, événements gardés |
| IV.3.2 | [`content/docs/exploitation/observabilite/metriques/demo.sh`](content/docs/exploitation/observabilite/metriques/demo.sh) | labo complet : ServiceMonitor, PromQL (débit par code, latence p95), kube-state-metrics |
| IV.3.3 | [`content/docs/exploitation/observabilite/alertes/demo.sh`](content/docs/exploitation/observabilite/alertes/demo.sh) | labo complet : PrometheusRule, PostgreSQL arrêté, alerte pending puis firing, Alertmanager |
| IV.4.1 | [`content/docs/exploitation/securite/espaces/demo.sh`](content/docs/exploitation/securite/espaces/demo.sh) | labo complet : ResourceQuota et LimitRange, 8 copies sous un quota de 4, réseau non isolé |
| IV.4.2 | [`content/docs/exploitation/securite/droits/demo.sh`](content/docs/exploitation/securite/droits/demo.sh) | labo complet : Role et RoleBinding, auth can-i, jeton de l'équipe, jeton default d'un pod |
| IV.4.3 | [`content/docs/exploitation/securite/durcir/demo.sh`](content/docs/exploitation/securite/durcir/demo.sh) | labo complet : Pod Security restricted, boutique et PostgreSQL durcis, NetworkPolicy |
| IV.5.1 | [`content/docs/exploitation/istio/sidecar/demo.sh`](content/docs/exploitation/istio/sidecar/demo.sh) | labo complet : injection du sidecar, identité SPIFFE reçue par la vitrine, PeerAuthentication STRICT |
| IV.5.2 | [`content/docs/exploitation/istio/routage/demo.sh`](content/docs/exploitation/istio/routage/demo.sh) | labo complet : canari 90/10 entre services, copie bloquée, délai et nouvelles tentatives |
| IV.5.3 | [`content/docs/exploitation/istio/cout/demo.sh`](content/docs/exploitation/istio/cout/demo.sh) | labo complet : latence avec et sans maillage, mémoire des proxys, compteurs lus dans les proxys |
| IV.6.1 | [`content/docs/exploitation/traces/instrumenter/demo.sh`](content/docs/exploitation/traces/instrumenter/demo.sh) | labo complet : boutique 0.5.0 et collecteur, une commande, du trace_id du journal à sa trace dans Tempo, puis dans Grafana (deux captures) |
| IV.6.2 | [`content/docs/exploitation/traces/chercher/demo.sh`](content/docs/exploitation/traces/chercher/demo.sh) | labo complet : TraceQL (durée, code, structure), commande bloquée par un verrou, calcul coûteux |
| IV.6.3 | [`content/docs/exploitation/traces/echantillonner/demo.sh`](content/docs/exploitation/traces/echantillonner/demo.sh) | labo complet : tout garder, 10 %, décision de l'appelant (traceparent), tail sampling au collecteur |
| V.1.1 | [`content/docs/industrialisation/helm-kustomize/kustomize/demo.sh`](content/docs/industrialisation/helm-kustomize/kustomize/demo.sh) | labo complet : base et déclinaisons Kustomize, ConfigMap générée qui relance le pod |
| V.1.2 | [`content/docs/industrialisation/helm-kustomize/helm/demo.sh`](content/docs/industrialisation/helm-kustomize/helm/demo.sh) | labo complet : chart de la boutique, install, upgrade, rollback, révisions dans des Secrets |
| V.1.3 | [`content/docs/industrialisation/helm-kustomize/versions/demo.sh`](content/docs/industrialisation/helm-kustomize/versions/demo.sh) | labo complet : version et appVersion, tag forcé, helm package, la charte Traefik |
| V.2.1 | [`content/docs/industrialisation/helmfile/fichier/demo.sh`](content/docs/industrialisation/helmfile/fichier/demo.sh) | labo complet : helmfile de la boutique et de sa vitrine, apply deux fois, ordre des needs |
| V.2.2 | [`content/docs/industrialisation/helmfile/diff/demo.sh`](content/docs/industrialisation/helmfile/diff/demo.sh) | labo complet : helmfile diff, code de sortie, dérive à la main et three-way-merge |
| V.2.3 | [`content/docs/industrialisation/helmfile/environnements/demo.sh`](content/docs/industrialisation/helmfile/environnements/demo.sh) | labo complet : recette et production dans un fichier, destroy |
| V.3.1 | [`content/docs/industrialisation/gitops/chaine/demo.sh`](content/docs/industrialisation/gitops/chaine/demo.sh) | GitHub et GHCR : exécutions du workflow de la boutique, étapes de la 0.4.0, image multi-architecture |
| V.3.2 | [`content/docs/industrialisation/gitops/argocd/demo.sh`](content/docs/industrialisation/gitops/argocd/demo.sh) | labo complet : dépôt Gitea, Application Argo CD, commit suivi avec et sans webhook |
| V.3.3 | [`content/docs/industrialisation/gitops/derive/demo.sh`](content/docs/industrialisation/gitops/derive/demo.sh) | labo complet : dérive avec et sans selfHeal, git revert, prune |
| V.4.1 | [`content/docs/industrialisation/cloud/delegue/demo.sh`](content/docs/industrialisation/cloud/delegue/demo.sh) | labo complet : plan de contrôle kubeadm, certificats, kubeadm upgrade plan, modules du labo |
| V.4.2 | [`content/docs/industrialisation/cloud/trois-clouds/demo.sh`](content/docs/industrialisation/cloud/trois-clouds/demo.sh) | labo complet, sans cloud : la boutique décrite pour EKS, AKS et GKE ; volumes, Ingress et identité sans contrôleur |
| V.4.3 | [`content/docs/industrialisation/cloud/choisir/demo.sh`](content/docs/industrialisation/cloud/choisir/demo.sh) | labo complet : inventaire des pods, ce qu'un cloud managé reprend et ce qui reste à vous |
| V.5.1 | [`content/docs/industrialisation/external-secrets/coffre/demo.sh`](content/docs/industrialisation/external-secrets/coffre/demo.sh) | labo complet : ESO installé, mot de passe dans Vault, SecretStore et ExternalSecret, boutique sans Secret dans git |
| V.5.2 | [`content/docs/industrialisation/external-secrets/rotation/demo.sh`](content/docs/industrialisation/external-secrets/rotation/demo.sh) | labo complet : rotation dans Vault, Secret suivi, pods à redémarrer, mot de passe changé dans PostgreSQL |
| V.5.3 | [`content/docs/industrialisation/external-secrets/acces/demo.sh`](content/docs/industrialisation/external-secrets/acces/demo.sh) | labo complet : autre espace de noms refusé par Vault, le même secret par ESO et par Vault Secrets Operator |
| V.5.4 | [`content/docs/industrialisation/external-secrets/dynamique/demo.sh`](content/docs/industrialisation/external-secrets/dynamique/demo.sh) | labo complet : moteur database de Vault, rotate-root, VaultDynamicSecret et Reloader, révocation |
| V.6.1 | [`content/docs/industrialisation/argocd-helmfile/plugin/demo.sh`](content/docs/industrialisation/argocd-helmfile/plugin/demo.sh) | labo complet : plugin helmfile, dépôt Gitea, Application rendue par le plugin, aucune release Helm |
| V.6.2 | [`content/docs/industrialisation/argocd-helmfile/rendu/demo.sh`](content/docs/industrialisation/argocd-helmfile/rendu/demo.sh) | labo complet : recette et production sur le même helmfile, commit sur la recette, dérive corrigée par selfHeal |
| V.6.3 | [`content/docs/industrialisation/argocd-helmfile/limites/demo.sh`](content/docs/industrialisation/argocd-helmfile/limites/demo.sh) | labo complet : needs perdu, helmfile cassé (ComparisonError), git revert |
| V.7.1 | [`content/docs/industrialisation/flux/controleurs/demo.sh`](content/docs/industrialisation/flux/controleurs/demo.sh) | labo complet : Flux installé, GitRepository et Kustomization, commit avec et sans réconciliation demandée, dérive |
| V.7.2 | [`content/docs/industrialisation/flux/helm/demo.sh`](content/docs/industrialisation/flux/helm/demo.sh) | labo complet : HelmRelease de la boutique et de la vitrine, dependsOn, historique Helm, rollback automatique |
| V.7.3 | [`content/docs/industrialisation/flux/choisir/demo.sh`](content/docs/industrialisation/flux/choisir/demo.sh) | labo complet : suspendre et reprendre, Argo CD et Flux côte à côte |
| V.8.1 | [`content/docs/industrialisation/operateur/ressource/demo.sh`](content/docs/industrialisation/operateur/ressource/demo.sh) | labo complet : CRD Boutique, validation par le serveur d'API, une Boutique sans contrôleur |
| V.8.2 | [`content/docs/industrialisation/operateur/reconcilier/demo.sh`](content/docs/industrialisation/operateur/reconcilier/demo.sh) | labo complet : l'opérateur, dérive défaite, réglage changé, statut et événements |
| V.8.3 | [`content/docs/industrialisation/operateur/cycle-de-vie/demo.sh`](content/docs/industrialisation/operateur/cycle-de-vie/demo.sh) | labo complet : ownerReferences, droits, élection du chef, finaliseur |
| A.1 | [`content/docs/annexes/glossaire/cluster/demo.sh`](content/docs/annexes/glossaire/cluster/demo.sh) | labo complet : objets du cluster (nom court, API, espace de noms), 268 types dont 195 par des CRD |
| A.2 | [`content/docs/annexes/glossaire/application/demo.sh`](content/docs/annexes/glossaire/application/demo.sh) | labo complet : objets de configuration, stockage, exposition, dimensionnement, sécurité |
| A.3 | [`content/docs/annexes/glossaire/industrialiser/demo.sh`](content/docs/annexes/glossaire/industrialiser/demo.sh) | labo complet : objets d'Argo CD, de Flux et des secrets externes |
| B.1 | [`content/docs/annexes/aide-memoire-kubectl/lire/demo.sh`](content/docs/annexes/aide-memoire-kubectl/lire/demo.sh) | labo complet : get, custom-columns, describe, jsonpath, logs -l --prefix, events, top, explain |
| B.2 | [`content/docs/annexes/aide-memoire-kubectl/agir/demo.sh`](content/docs/annexes/aide-memoire-kubectl/agir/demo.sh) | labo complet : diff, apply, scale, set env, label, annotate, patch, rollout history, undo, restart, delete |
| B.3 | [`content/docs/annexes/aide-memoire-kubectl/entrer/demo.sh`](content/docs/annexes/aide-memoire-kubectl/entrer/demo.sh) | labo complet : exec, cp, port-forward, debug (conteneur éphémère), run --rm, contextes, auth can-i |
| D.1 | [`content/docs/annexes/pieges/configuration/demo.sh`](content/docs/annexes/pieges/configuration/demo.sh) | labo complet : Secret en base64, ConfigMap en variable figée, yes et 1.10 en YAML, image sans tag |
| D.2 | [`content/docs/annexes/pieges/ressources/demo.sh`](content/docs/annexes/pieges/ressources/demo.sh) | labo complet : BestEffort, Pending pour toujours, OOMKilled 137, liveness trop pressée |
| D.3 | [`content/docs/annexes/pieges/reseau/demo.sh`](content/docs/annexes/pieges/reseau/demo.sh) | labo complet : sélecteur fautif, mauvais targetPort, pod sans contrôleur, PID 1 sourd à SIGTERM (32 s contre 1 s) |
| E.1 | [`content/docs/annexes/rusternetes/api/demo.sh`](content/docs/annexes/rusternetes/api/demo.sh) | VM rusternetes : deux serveurs d'API, la boutique telle quelle, sonde, ReplicaSet, rollout undo |
| E.2 | [`content/docs/annexes/rusternetes/console/demo.sh`](content/docs/annexes/rusternetes/console/demo.sh) | VM rusternetes : la boutique en marche, huit captures de la console (Chrome sans interface) |
| E.3 | [`content/docs/annexes/rusternetes/ecarts/demo.sh`](content/docs/annexes/rusternetes/ecarts/demo.sh) | VM rusternetes : colonnes de kubectl, authentification coupée, NetworkPolicy, liveness sans redémarrage, noms de conteneurs |
| F.1 | [`content/docs/annexes/argocd-helmfile/installer/demo.sh`](content/docs/annexes/argocd-helmfile/installer/demo.sh) | labo complet : installation du plugin helmfile dans le repo-server d'Argo CD |
| F.2 | [`content/docs/annexes/argocd-helmfile/verifier/demo.sh`](content/docs/annexes/argocd-helmfile/verifier/demo.sh) | labo complet : mauvais nom de plugin, journal du plugin, plugin retiré puis remis |
| G.1 | [`content/docs/annexes/reloader/installer/demo.sh`](content/docs/annexes/reloader/installer/demo.sh) | labo complet : Reloader installé, ConfigMap changé sans puis avec l'annotation auto |
| G.2 | [`content/docs/annexes/reloader/cibler/demo.sh`](content/docs/annexes/reloader/cibler/demo.sh) | labo complet : auto et reload, requêtes pendant un redémarrage, configuration fausse |
| G.3 | [`content/docs/annexes/reloader/rotation/demo.sh`](content/docs/annexes/reloader/rotation/demo.sh) | labo complet : mot de passe tourné dans Vault, ESO, Reloader, puis PostgreSQL |
| C.1 | [`content/docs/annexes/labo-local/minikube/demo.sh`](content/docs/annexes/labo-local/minikube/demo.sh) | le labo léger : nœuds, conteneurs Podman, limites |

## Construire

Prérequis : [Hugo](https://gohugo.io/) extended et Go (le thème
[Hugo Book](https://github.com/alex-shpak/hugo-book) est un module Hugo).
`make help` liste les raccourcis :

```bash
make serve        # http://localhost:1313/k8s-demystified/
make verifie      # construction, liens, numérotation, licence, exemples
make pdf          # le livre en PDF (Docker ou Podman)
make release V=0.2.0 T="Chapitre II.3 Le Pod"
```

## Le labo et l'application fil rouge

Les exercices tournent sur un cluster minikube de trois nœuds, aux versions de
[`versions.env`](versions.env) :

```bash
make labo         # crée le cluster (podman ou docker)
make labo-image   # construit l'image de la boutique et la charge dans le cluster
make labo-essai   # vérifie que la boutique et sa base tournent
make labo-arrete  # arrête le cluster sans le supprimer
```

Les parties III à V utilisent un labo complet : quatre VM (Vagrant et
VirtualBox) montées par [k8s-provisioner](https://github.com/gilmararaujo/k8s-provisioner),
avec MetalLB, NFS, Istio, Vault, Prometheus, Grafana et Argo CD (annexe C) :

```bash
make labo-complet        # VirtualBox, Vagrant et Go requis ; 20 Go de mémoire
export KUBECONFIG=$HOME/.kube/config-k8s-lab  # $HOME, et non ~ (fish)
```

Interfaces web du labo complet (après l'étape `sudo` de l'annexe C ;
`make labo-complet-urls` les vérifie) :

| Interface | URL | Compte | Mot de passe |
|---|---|---|---|
| Grafana | <https://grafana.lab.internal/> | `admin` | `make labo-complet-mdp N=grafana` |
| Argo CD | <https://argocd.lab.internal/> | `admin` | `make labo-complet-mdp N=argocd` |
| Gitea | <https://gitea.lab.internal:3000/> | `labadmin` | `make labo-complet-mdp N=gitea` |
| Keycloak (console) | <https://keycloak.lab.internal/admin/> | `admin` | `make labo-complet-mdp N=keycloak` |
| Vault | <https://vault.lab.internal:8200/ui/> | jeton racine | `make labo-complet-mdp N=vault` |
| Prometheus | <https://prometheus.lab.internal/> | aucun | — |
| Alertmanager | <https://alertmanager.lab.internal/> | aucun | — |
| Kiali | <https://kiali.lab.internal/kiali/> | aucun (mode anonyme) | — |
| Connexion unique (Keycloak) | bouton « Keycloak » de Grafana, Argo CD, Gitea | `k8sadmin` | `make labo-complet-mdp N=sso` |

L'annexe E fait tourner [rusternetes](https://calfonso.github.io/rusternetes/),
une réimplémentation de Kubernetes en Rust, dans sa propre VM (construit dans
la VM, jamais sur le poste) :

```bash
make labo-rusternetes    # VirtualBox et Vagrant ; 8 Go de mémoire ; 30 min la première fois
export KUBECONFIG=$HOME/.kube/config-rusternetes
# console : http://192.168.56.40:6443/console/
```

L'application fil rouge, l'API de la boutique en Go et PostgreSQL, est décrite
dans [`exemples/boutique/`](exemples/boutique/).

Le site et le PDF sont publiés sur GitHub Pages à chaque fusion dans `main`
(`.github/workflows/pages.yml`).

## Organisation

```
content/docs/<partie>/<chapitre>/   un chapitre : _index.md et trois pages
exemples/boutique/                  l'API fil rouge (Go, PostgreSQL), sa CI GitHub Actions
labo/                               les labos : léger (minikube), complet (k8s-provisioner)
tools/                              captures d'écran de k9s en SVG (k9s-capture.sh)
static/couverture.svg               couverture du site et du PDF
archives/                           anciennes notes, à reprendre dans les chapitres
TODO.md                             suivi de la rédaction (non publié)
```

Développement en git flow : une branche `feature/<chapitre>` par chapitre,
`main` ne reçoit que des versions.

## Soutenir

Ce livre est gratuit. S'il vous a été utile, vous pouvez offrir un café à
l'auteur : <https://buymeacoffee.com/laurentpoirierfr>.

<a href="https://buymeacoffee.com/laurentpoirierfr"><img src="static/soutenir/bmc_qr.png" alt="QR code vers buymeacoffee.com/laurentpoirierfr" width="160"></a>

## Licence

Le texte, les schémas, le site et le PDF sont sous licence
[CC BY-NC-ND 4.0](https://creativecommons.org/licenses/by-nc-nd/4.0/deed.fr) ;
le code (exemples, scripts, manifestes, chaîne de construction) sous licence
MIT. Détails dans [`LICENSE.md`](LICENSE.md).
