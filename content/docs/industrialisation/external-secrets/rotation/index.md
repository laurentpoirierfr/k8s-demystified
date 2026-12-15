---
title: "V.5.2 La rotation"
weight: 2
---

# V.5.2 La rotation

## Changer un mot de passe, et tout ce qui en dépend

Un mot de passe se change : il a fuité, un collègue est parti, la règle de
l'entreprise le demande tous les trois mois. Avec un coffre, le geste est
simple : une nouvelle version, dans Vault. Mais un mot de passe a **deux
bouts** : celui qui le présente (la boutique), et celui qui le vérifie
(PostgreSQL). Et entre Vault et la boutique, plusieurs copies : le Secret
Kubernetes, puis la variable d'environnement de chaque pod, figée à son
démarrage.

## La démonstration

Le script [`demo.sh`](demo.sh) déploie la boutique dans le **labo
complet**, avec son mot de passe lu dans Vault par ESO (comme à la page
précédente), puis le change dans Vault. Les mots de passe sont tirés au
hasard et jamais affichés : on suit une **empreinte** du Secret. Sortie
complète : [`resultats.txt`](resultats.txt).

```text
la boutique : {"statut":"prêt"} ; empreinte du Secret : 5be00c9cace0
```

**Le mot de passe change dans Vault** :

```text
== 1. Le mot de passe change dans Vault
  secret/boutique/postgres, version 2
  Secret postgres mis à jour 9 s plus tard ; empreinte : db801101c376
```

ESO relit Vault toutes les 15 s (`refreshInterval`) : le Secret a suivi en
une dizaine de secondes. Par défaut, c'est toutes les heures.

**Et la boutique ?**

```text
== 2. Et la boutique ?
  sans redémarrer : {"statut":"prêt"}
  après rollout restart (30 s) :
    boutique-7b9f5768c5-4kw7m 1/1 Running
    boutique-7b9f5768c5-4zv8r 1/1 Running
    boutique-8cd6f4957-6f7v2 0/1 Running
  le journal de boutique-8cd6f4957-6f7v2 :
    failed to connect to `user=postgres database=`: 10.105.149.209:5432
    (postgres): tls error: server refused TLS connection
    10.105.149.209:5432 (postgres): failed SASL auth: FATAL: password
    authentication failed for user "postgres" (SQLSTATE 28P01)
```

Sans redémarrage, rien ne change pour la boutique : ses pods ont lu le mot
de passe au démarrage, dans une variable d'environnement, et PostgreSQL
accepte toujours l'ancien. Après un `rollout restart`, la nouvelle copie
reçoit le **nouveau** mot de passe, que PostgreSQL **refuse** : elle ne
devient jamais prête. Les anciennes copies continuent de servir (le
déploiement progressif du chapitre II.4 attend la nouvelle), et la panne
reste contenue. Le script annule ce déploiement.

**Le mot de passe changé aussi dans PostgreSQL** :

```text
== 3. Le mot de passe changé aussi dans PostgreSQL
  ALTER USER postgres PASSWORD …, par psql
  après un nouveau rollout restart : {"statut":"prêt"}
    boutique-bcfdbd449-68f9r 1/1 Running
    boutique-bcfdbd449-fkvpf 1/1 Running
```

Une fois le mot de passe changé dans la base (par `ALTER USER`), un nouveau
redémarrage remet tout d'accord. L'ordre compte : changer le vérificateur
avant le présentateur coupe les copies en place ; l'inverse fait échouer
les nouvelles. Une rotation sans interruption demande donc **deux** mots de
passe valides pendant la bascule (deux utilisateurs, alternés), ou un coffre
qui gère lui-même la base.

> [!TIP]
> C'est ce que font les **secrets dynamiques** de Vault : son moteur
> `database` crée, pour chaque copie de la boutique, un utilisateur
> PostgreSQL à durée de vie limitée, et le supprime à l'échéance. Plus de
> mot de passe partagé, plus de rotation à organiser. ESO et Vault Secrets
> Operator savent les demander (`VaultDynamicSecret`, page
> [V.5.4](../dynamique/)).

> [!NOTE]
> Pour qu'un pod suive un Secret sans redémarrage manuel, il faut un
> déclencheur : ESO n'en a pas ; un outil comme
> [Reloader](../../../annexes/reloader/) (annexe G) redémarre les
> Deployments dont un Secret change ; Vault Secrets Operator le fait lui-même
> (`rolloutRestartTargets`). Lire le secret dans un fichier monté, plutôt
> qu'une variable, permet à l'application de le relire sans redémarrer
> (chapitre III.1.3).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Revenir à la version 1 du mot de passe dans Vault (`secret/metadata`,
   puis `secret/data` avec `version`) : ESO suit-il ?
3. Passer `refreshInterval` à `0`. Quand ESO relit-il Vault ?
