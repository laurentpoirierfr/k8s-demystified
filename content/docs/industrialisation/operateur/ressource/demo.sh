#!/usr/bin/env bash
# Chapitre V.8.1 : une ressource à soi, la CRD Boutique.
#   make labo-complet && ./demo.sh
#
# 1. Installer la CRD : Kubernetes apprend le mot « Boutique ».
# 2. Le serveur d'API valide : trop de copies, pas de Secret : refusé ;
#    une Boutique correcte reçoit ses valeurs par défaut.
# 3. Et rien ne se passe : sans contrôleur, une Boutique n'est qu'une
#    donnée rangée dans etcd.
#
# Labo complet (KUBECONFIG_LABO) ; tout est supprimé à la fin, CRD
# comprise. Durée : environ 1 minute.
set -euo pipefail
cd "$(dirname "$0")"
source ../commun.sh

base

titre "1. Installer la CRD"
# les manifestes de l'opérateur sont dans exemples/operateur
(cd "$OP" && montre kubectl apply -f config/crd/ \| fold -w 76)
kubectl wait --for=condition=Established crd/boutiques.demystified.laurentpoirierfr.github.io >/dev/null
montre kubectl api-resources --api-group=demystified.laurentpoirierfr.github.io \
	\| awk "'{print \$1, \$2, \$4, \$5}'" \| column -t
# le schéma met quelques secondes à rejoindre l'OpenAPI du serveur
until kubectl explain boutique.spec.base >/dev/null 2>&1; do sleep 1; done
montre kubectl explain boutique.spec.base \| sed -n "'/^FIELDS/,\$p'" \| cat -s

titre "2. Le serveur d'API valide"
montre kubectl apply -f invalide.yaml 2\>\&1 \| fold -s -w 76 \| sed "'s/ *\$//'" || true
(cd "$OP" && montre kubectl apply -f config/exemples/boutique.yaml)
montre kubectl -n boutique get boutique boutique -o yaml \| sed -n "'/^spec:/,/^status/p'"

titre "3. Et rien ne se passe"
sleep 10
montre kubectl -n boutique get boutiques
montre kubectl -n boutique get deployments,services
