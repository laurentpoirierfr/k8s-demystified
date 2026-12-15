#!/usr/bin/env bash
# Annexe D.2 : les pièges des ressources et des sondes.
#   make labo-complet && ./demo.sh
#
# 1. Sans requests : BestEffort, le premier expulsé.
# 2. Des requests trop grandes : Pending, pour toujours.
# 3. Une limit de mémoire dépassée : OOMKilled, code 137.
# 4. Une sonde liveness plus pressée que l'application : elle ne démarre
#    jamais.
#
# Labo complet par défaut (KUBECONFIG_LABO) ; crée l'espace de noms pieges,
# supprimé à la fin. Durée : environ 2 minutes.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=../commun.sh
. ../commun.sh
trap efface EXIT
neuf
k apply -f pods.yaml >/dev/null
k wait --for=condition=Ready pod/sans-requests --timeout=120s >/dev/null

titre "1. Sans requests"
montre 3 kubectl get pod sans-requests -n pieges -o jsonpath="'{.status.qosClass}'" \; echo

titre "2. Des requests trop grandes"
until k get events --field-selector involvedObject.name=gourmand,reason=FailedScheduling \
	--no-headers 2>/dev/null | grep -q .; do sleep 1; done
montre 3 kubectl get pod gourmand -n pieges
montre 4 kubectl get events -n pieges --field-selector involvedObject.name=gourmand \
	-o jsonpath="'{.items[0].message}'" \; echo

titre "3. Une limit de mémoire dépassée"
until [ -n "$(k get pod fuite -o jsonpath='{.status.containerStatuses[0].lastState.terminated.reason}')" ]; do sleep 1; done
montre 3 kubectl get pod fuite -n pieges -o jsonpath="'{.status.containerStatuses[0].lastState.terminated.reason} {.status.containerStatuses[0].lastState.terminated.exitCode}'" \; echo

titre "4. Une sonde liveness trop pressée"
until [ "$(k get pod lent -o jsonpath='{.status.containerStatuses[0].state.waiting.reason}')" = CrashLoopBackOff ]; do sleep 1; done
montre 3 kubectl get pod lent -n pieges
montre 9 kubectl get events -n pieges --field-selector involvedObject.name=lent \
	--sort-by=.firstTimestamp -o custom-columns=RAISON:.reason,FOIS:.count
montre 4 kubectl get events -n pieges --field-selector involvedObject.name=lent,reason=Killing \
	-o jsonpath="'{.items[0].message}'" \; echo
