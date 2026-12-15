---
title: "G.3 Un secret tourné"
weight: 3
---

# G.3 Un secret tourné

## Le cas du chapitre V.5

Au chapitre [V.5.2](../../../industrialisation/external-secrets/rotation/),
le mot de passe de la base changeait dans Vault ; ESO recopiait le
nouveau dans le Secret `postgres` en quelques secondes ; la boutique,
elle, gardait l'ancien jusqu'à un `kubectl rollout restart` à la main. Le
chapitre notait qu'ESO n'a pas de déclencheur, et qu'un outil comme
Reloader en sert. Le voici, sur le même montage : Vault, ESO, la boutique
du chapitre III.5 et ses sondes, un client qui compte les réponses.
[`demo.sh`](demo.sh) ([résultats](resultats.txt)) tire les mots de passe
au hasard, et ne les affiche jamais.

```text
== 1. La boutique suit le Secret postgres
$ kubectl -n boutique annotate deploy boutique \
    secret.reloader.stakater.com/reload=postgres
deployment.apps/boutique annotated
  révision 1 ; empreinte du Secret : 47c45713f412
```

`secret.reloader.stakater.com/reload` plutôt que `auto` : la boutique
utilise aussi le ConfigMap de ses réglages ; ici, seul le mot de passe
doit la faire redémarrer. PostgreSQL, qui lit le même Secret, n'est pas
annoté : redémarrer la base ne change pas son mot de passe, qu'elle ne
lit qu'à sa création.

## Le mot de passe change dans Vault

```text
== 2. Le mot de passe change dans Vault
  secret/boutique/postgres, version 2
  Secret postgres mis à jour par ESO 2 s plus tard
  révision 2 de la boutique 2 s plus tard
  90 s de requêtes pendant ce temps :
  733 × 200
  boutique-78746f8cd7-k6xz4 0/1 Running 83s
  boutique-7b9f5768c5-9bt7p 1/1 Running 2m7s
  boutique-7b9f5768c5-q5bd7 1/1 Running 2m7s
$ kubectl -n boutique get deploy boutique
NAME       READY   UP-TO-DATE   AVAILABLE   AGE
boutique   2/2     1            2           2m7s
  le journal de boutique-78746f8cd7-k6xz4 :
    failed to connect to `user=postgres database=`: 10.111.169.95:5432
    (postgres): tls error: server refused TLS connection 10.111.169.95:5432
    (postgres): failed SASL auth: FATAL: password authentication failed for
    user "postgres" (SQLSTATE 28P01)
```

La chaîne fonctionne : Vault, ESO, le Secret, Reloader, une nouvelle
révision, sans personne. Mais la nouvelle copie a le nouveau mot de
passe, et PostgreSQL l'ancien : elle ne se connecte pas, n'est jamais
prête, et le remplacement s'arrête là. Les deux anciennes copies, elles,
servent toujours : elles ont l'ancien mot de passe, que la base accepte
encore. Comme pour
la configuration fausse de la page précédente, la sonde readiness évite
la panne ; elle ne fait pas aboutir la mise à jour.

## Le mot de passe changé aussi dans PostgreSQL

```text
== 3. Le mot de passe changé aussi dans PostgreSQL
  ALTER USER postgres PASSWORD …, par psql
  mise à jour terminée 16 s plus tard
  60 s de requêtes pendant ce temps :
  514 × 200
  boutique-78746f8cd7-k6xz4 1/1 Running 2m23s
  boutique-78746f8cd7-rmfxr 1/1 Running 48s
```

Le nouveau mot de passe dans PostgreSQL, la nouvelle copie se connecte
(la boutique réessaie toute seule, chapitre III.4), devient prête, et le
remplacement se termine. Pendant ces quelques secondes, les anciennes
copies servent avec leurs connexions déjà ouvertes : PostgreSQL ne
vérifie le mot de passe qu'à l'ouverture d'une connexion. Reloader a fait
sa part ; changer le mot de
passe **dans la base** reste à faire, par quelqu'un ou par un outil. Les
secrets dynamiques de Vault (chapitre V.5.2) règlent ce problème à la
source : chaque copie reçoit son propre utilisateur, créé par Vault dans
la base ; le Secret change, la copie redémarre avec des identifiants
déjà valables.

## Reloader et les autres façons de faire

| Façon | Comment le pod redémarre | Quand la préférer |
|---|---|---|
| Fichier monté, relu par l'application | il ne redémarre pas : le fichier change en une minute environ (III.1.1) | l'application sait relire sa configuration |
| Nom à empreinte, Kustomize (III.1.3) | le nom du ConfigMap change, donc le modèle de pod | la configuration vit dans git, comme le Deployment |
| Annotation `checksum/config`, Helm (V.1.2) | l'empreinte change, donc le modèle de pod | la configuration est dans la charte |
| `rolloutRestartTargets`, Vault Secrets Operator (V.5.3) | l'opérateur redémarre les objets listés | les secrets viennent de Vault, par VSO |
| Reloader | le contrôleur change le modèle de pod | l'objet change hors de git : ESO, cert-manager, un opérateur, une modification à la main |

Les deux premières façons gardent tout dans git : le redémarrage est une
conséquence d'un commit, relu et tracé. Reloader réagit à ce qui change
**dans le cluster**, d'où qu'il vienne : c'est sa force pour les Secrets
qu'un opérateur renouvelle (un certificat de cert-manager, un mot de
passe d'ESO), et son risque pour une modification à la main.

## Ce qu'il faut retenir de l'annexe

- **Kubernetes ne relie pas un ConfigMap ou un Secret aux pods qui
  l'utilisent** : une variable d'environnement ne change jamais dans un
  pod qui tourne (G.1).
- **Reloader fait le lien** : il change le modèle de pod (une empreinte),
  et le Deployment fait un remplacement progressif ordinaire, avec sa
  révision et son `rollout undo` (G.1).
- **On choisit ce qui redémarre** : `auto` pour ce que le pod utilise,
  `…/reload` pour un objet nommé, `search` et `match` pour laisser le
  ConfigMap décider (G.2).
- **Les sondes font le reste** : sans perte de requête quand tout va
  bien, sans panne quand la nouvelle configuration est fausse (G.2).
- **Reloader ne vérifie rien** : une faute dans un ConfigMap suivi part
  aussitôt ; un mot de passe tourné doit l'être aussi dans la base (G.2,
  G.3).
- **Dans git, un nom à empreinte suffit** ; Reloader sert pour ce qui
  change hors de git, comme les Secrets d'ESO (G.3).
