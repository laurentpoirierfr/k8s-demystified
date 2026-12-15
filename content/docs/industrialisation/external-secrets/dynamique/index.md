---
title: "V.5.4 Des identifiants à durée de vie"
weight: 4
---

# V.5.4 Des identifiants à durée de vie

## Un mot de passe qui n'a pas besoin de rotation

La page V.5.2 a montré qu'une rotation a deux bouts : le Secret suit, mais
la base doit changer aussi, et quelqu'un doit s'en charger. Les **secrets
dynamiques** de Vault retournent le problème : il n'y a plus de mot de
passe à faire tourner. Vault détient le compte d'administration de la
base ; chaque fois qu'on lui demande des identifiants, il **crée un
utilisateur** PostgreSQL, neuf, avec une durée de vie (un **bail**,
*lease*). À l'échéance, il le supprime. Un identifiant volé ne sert que
quelques minutes ; chaque pod, ou chaque minute, a le sien, et la base sait
qui s'est connecté.

C'est le **moteur database** de Vault. ESO sait le lire avec un
**générateur** : le `VaultDynamicSecret`, qui remplace la référence fixe
(`remoteRef`) de l'ExternalSecret.

## La démonstration

Le script [`demo.sh`](demo.sh) configure le moteur dans le Vault du
**labo complet**, puis branche la boutique dessus. Sortie complète :
[`resultats.txt`](resultats.txt). Vault tourne hors de la grappe, sur la
VM `storage` : il joint PostgreSQL par un port ouvert sur les nœuds
([`postgres-nodeport.yaml`](postgres-nodeport.yaml)). Les droits de la
boutique sont portés par un rôle PostgreSQL sans connexion,
`boutique_app` ; chaque utilisateur créé par Vault en est membre.

```text
== 1. Le moteur database de Vault
  rôle boutique : CREATE ROLE … VALID UNTIL … IN ROLE boutique_app
  durée de vie 2 min (10 min au plus, renouvellements compris)
  révocation : pg_terminate_backend, puis DROP ROLE
  lecture 1 : utilisateur v-root-boutique-ymXn…-1797359592, bail de 120 s
  lecture 2 : utilisateur v-root-boutique-BVpT…-1797359592, bail de 120 s
  dans PostgreSQL :
  v-root-boutique-ymXn…-1797359592  expire 18:35:17
  v-root-boutique-BVpT…-1797359592  expire 18:35:17
```

Deux lectures, deux utilisateurs, chacun pour **120 secondes**
(`default_ttl`). Le nom dit qui l'a demandé (`root` : le jeton racine du
script ; ESO, plus bas, apparaîtra en `kubernet`) et quand. La date
d'expiration est aussi écrite dans PostgreSQL (`VALID UNTIL`) : même si
Vault tombe, l'utilisateur ne peut plus se connecter après l'échéance.
Mais `VALID UNTIL` n'arrête que les **nouvelles** connexions ; c'est
pourquoi la révocation commence par `pg_terminate_backend`, qui coupe
celles en cours, avant `DROP ROLE`.

```text
== 2. Seul Vault connaît le mot de passe de l'administrateur
  rotate-root : Vault a changé le mot de passe de postgres
  le mot de passe du Secret postgres, essayé par le réseau :
  connection to server at "postgres" (10.107.225.177), port 5432 failed:
  FATAL:  password authentication failed for user "postgres"
```

`rotate-root` change le mot de passe de l'administrateur, et Vault ne le
dit à personne : celui que le script avait mis dans le Secret `postgres`
est refusé. Plus personne, ni l'équipe ni git, ne détient d'accès
permanent à la base ; tout passe par Vault, qui garde la trace de chaque
bail.

## ESO demande, Reloader redémarre

Le générateur se déclare comme un SecretStore, avec la même identité
(le compte `boutique-secrets`), et l'ExternalSecret y puise
([`generateur.yaml`](generateur.yaml)) :

```yaml
spec:
  refreshInterval: 1m             # un nouvel utilisateur chaque minute
  target:
    name: postgres-dynamique      # clés username et password
  dataFrom:
    - sourceRef:
        generatorRef:
          apiVersion: generators.external-secrets.io/v1alpha1
          kind: VaultDynamicSecret
          name: postgres
```

À chaque `refreshInterval`, ESO **redemande** : un nouvel utilisateur, un
nouveau Secret. Un pod lit ses variables d'environnement au démarrage ;
Reloader (annexe G) le remplace quand le Secret change
([`boutique-dynamique.yaml`](boutique-dynamique.yaml)). La politique de
Vault ne donne plus que `read` sur `boutique-db/creds/boutique`.

![Chaque minute un nouvel utilisateur, qui vit deux minutes ; les pods sont remplacés avant que leur utilisateur expire](chevauchement.svg)

```text
== 3. Des identifiants neufs chaque minute
$ kubectl apply -f generateur.yaml
vaultdynamicsecret.generators.external-secrets.io/postgres created
externalsecret.external-secrets.io/postgres created
  Secret postgres-dynamique : utilisateur v-kubernet-boutique-HWn6…-1797359593
$ kubectl -n boutique patch deployment boutique --patch-file \
    boutique-dynamique.yaml
deployment.apps/boutique patched
  la boutique est connectée en :
  postgres : 1 connexion(s)
  v-kubernet-boutique-HWn6…-1797359593 : 2 connexion(s)
  pendant 4 minutes (toutes les 40 s) :
  temps  utilisateur du Secret              révision    utilisateurs v-
  0 s    v-kubernet-boutique-HWn6…-1797359593 2            3
  40 s   v-kubernet-boutique-1w5y…-1797359653 3            5
  81 s   v-kubernet-boutique-5H4X…-1797359653 4            5
  121 s  v-kubernet-boutique-z2lN…-1797359713 5            3
  161 s  v-kubernet-boutique-Deh7…-1797359773 6            2
  201 s  v-kubernet-boutique-Deh7…-1797359773 6            2
  242 s  v-kubernet-boutique-n0BU…-1797359834 7            2
  réponses du client :
    1069 × 200
  PostgreSQL, maintenant :
  v-kubernet-boutique-Deh7…-1797359773  expire 18:38:18
  v-kubernet-boutique-n0BU…-1797359834  expire 18:39:19
```

Pendant quatre minutes, le Secret a changé six fois, et les pods ont été
remplacés à chaque fois (la révision passe de 2 à 7) ; les anciens
utilisateurs disparaissent à leur échéance, il n'en reste que deux. Le
client a reçu **1 069 réponses, toutes en 200** : les durées de vie se
chevauchent, chaque pod est remplacé avant que son utilisateur expire.
Six changements en quatre minutes, et non quatre : le suffixe du nom est
la seconde de création, et deux utilisateurs portent la même (…653) ; ESO
a demandé deux fois de suite, et ce Secret de plus a coûté un redémarrage
de plus. Avec des identifiants dynamiques, chaque génération inattendue
est un redémarrage.

> [!WARNING]
> Le piège rencontré en écrivant cette page : sans `PGDATABASE`, le pilote
> pgx (comme `psql`) prend le **nom de l'utilisateur** comme nom de base.
> Avec `postgres`, la base `postgres` existait ; avec
> `v-kubernet-boutique-…`, elle n'existe pas, et les nouveaux pods
> n'étaient jamais prêts, pendant que les anciens servaient toujours. Le
> correctif fixe donc `PGDATABASE=postgres`.

```text
== 4. Tout révoquer
$ vault PUT sys/leases/revoke-prefix/boutique-db/creds/boutique
  utilisateurs v- dans PostgreSQL : 0
  connexions de la boutique :
  postgres : 1 connexion(s)
  réponses après la révocation : 304, dont 58 en erreur
  erreurs de la seconde 0 à la seconde 34
    34 × 000
    246 × 200
    24 × 500
  la boutique, reconnectée en :
  postgres : 1 connexion(s)
  v-kubernet-boutique-zKU0…-1797359954 : 2 connexion(s)
```

`revoke-prefix` est le **bouton rouge** : en cas de fuite, tous les
utilisateurs de la boutique disparaissent d'un coup, et leurs connexions
sont coupées. La seule connexion `postgres` qui reste est celle de Vault
lui-même. La boutique perd sa base jusqu'au rafraîchissement suivant
d'ESO : 34 secondes d'erreurs (58 réponses sur 304 : des 500, et des
appels sans réponse, `000`, quand aucun pod n'était prêt), puis un nouvel
utilisateur, de nouveaux pods, et des 200. Lors d'un premier essai :
36 secondes, 58 erreurs sur 284. Pour revenir plus vite, on force ESO à redemander
(annotation `force-sync` de l'ExternalSecret) juste après la révocation.

## Le prix

- **Un appel à Vault par rafraîchissement, un redémarrage de pods par
  minute** : c'est réglable (une heure de rafraîchissement, deux de durée
  de vie), mais la règle du schéma demeure : durée de vie bien plus longue
  que le rafraîchissement et le remplacement des pods.
- **Vault devient indispensable** : s'il tombe, aucun nouveau pod ne
  démarre, et à l'échéance (`VALID UNTIL`), PostgreSQL refuse les
  nouvelles connexions des pods existants.
- **Les droits passent par un rôle** (`boutique_app`) : un utilisateur
  supprimé ne doit rien posséder, sinon `DROP ROLE` échoue. Les tables
  appartiennent à l'administrateur, et les migrations de schéma doivent
  tourner avec un compte qui en a le droit.
- **Vault Secrets Operator** fait la même chose avec un `VaultDynamicSecret`
  à lui, et sait **renouveler** le bail au lieu d'en demander un nouveau,
  puis redémarrer les pods lui-même (`rolloutRestartTargets`) ; c'est le
  cas d'usage où il dépasse ESO (page précédente).

## Ce qu'il faut retenir du chapitre

- **Un secret n'a rien à faire dans git**, pas même encodé en base64 : le
  mot de passe de PostgreSQL y figurait dans 14 fichiers (V.5.1).
- **ESO recopie le secret d'un coffre en Secret Kubernetes** ; git ne garde
  que le SecretStore (où, et avec quelle identité) et l'ExternalSecret
  (quoi, et sous quel nom).
- **L'identité, c'est le compte de service** : Vault vérifie son jeton
  auprès du serveur d'API ; un autre espace de noms est refusé
  (`namespace not authorized`) (V.5.3).
- **Une rotation a deux bouts** : le Secret suit en une dizaine de
  secondes, mais les pods gardent l'ancienne valeur jusqu'au redémarrage,
  et la base doit changer elle aussi (V.5.2).
- **Les secrets dynamiques suppriment la rotation** : un utilisateur par
  demande, qui expire seul ; personne ne garde d'accès permanent ; un
  bouton rouge révoque tout (V.5.4).
- **ESO pour la neutralité** entre coffres ; **VSO** pour tout Vault (secrets
  dynamiques renouvelés, PKI, redémarrage) ; **injecteur ou CSI** pour
  qu'aucun secret ne passe par etcd.

Le chapitre V.4 se demande où faire tourner tout cela : un cloud managé, ou
son propre cluster.
