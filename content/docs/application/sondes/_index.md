---
title: "III.4 Health checks : liveness, readiness, startup"
bookCollapseSection: true
weight: 4
---

# Chapitre III.4 — Health checks : liveness, readiness, startup

Kubernetes relance un conteneur qui s'arrête. Mais un conteneur qui tourne
sans répondre, qui met une minute à démarrer, ou dont la base vient de
tomber, il ne le reconnaît pas tout seul : il faut le lui dire. Ce chapitre
pose les trois **sondes** du kubelet sur la boutique, montre ce que chacune
répare, et ce que la mauvaise sonde peut casser.

Il tourne sur le **labo complet** ([annexe
C.2](../../annexes/labo-local/k8s-provisioner/)), avec la boutique 0.3.0, qui
sait simuler une panne. La configuration de référence est
[`boutique.yaml`](boutique.yaml) ; chaque démonstration en retire ou en
modifie une sonde.

## Le fil rouge : la boutique doit se réparer seule

| Situation | Ce qu'il faut savoir |
|---|---|
| Une copie est bloquée, mais son processus tourne | la sonde liveness, et ce qu'un redémarrage répare |
| Une copie ne peut pas servir pour l'instant | la sonde readiness : retirer sans tuer |
| La boutique met une minute à démarrer | la sonde startup, et `CrashLoopBackOff` |
| PostgreSQL tombe | ce que chaque sonde doit vérifier, et ce qu'elle ne doit pas |

Résultats clés des démonstrations :

| Mesure | Résultat |
|---|---|
| Copie bloquée, sans sonde liveness | `Running`, 0 redémarrage, indéfiniment ; retirée du Service par la readiness |
| Copie bloquée, avec la liveness (3 × 5 s) | redémarrée à +21 s, prête à +22 s |
| Démarrage de 60 s, liveness seule | jamais prête : 10 redémarrages en 3 min, `CrashLoopBackOff` |
| Démarrage de 60 s, avec la sonde startup | 2 copies prêtes à 66 s, 0 redémarrage |
| Base arrêtée 150 s, liveness sur `/healthz` | 0 redémarrage ; prêtes 5 s après le retour de la base |
| Base arrêtée 150 s, liveness sur `/readyz`, sans startup | 10 redémarrages, `CrashLoopBackOff` ; prêtes 98 s après le retour |

## Plan du chapitre

1. [Vivant ou bloqué](vie/) : les trois sondes, la liveness et son temps de
   réaction.
2. [Un démarrage lent](demarrage/) : la sonde startup.
3. [La mauvaise sonde](piege/) : quand la liveness dépend de la base.
