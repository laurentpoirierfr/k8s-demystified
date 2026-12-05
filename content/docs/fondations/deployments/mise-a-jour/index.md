---
title: "II.4.2 La mise à jour progressive"
weight: 2
---

# II.4.2 La mise à jour progressive

## Une copie à la fois

Quand le modèle de pod change (une nouvelle image, une variable
d'environnement), le Deployment crée un nouveau ReplicaSet et remplace les
copies **progressivement** (*rolling update*). Deux réglages fixent le rythme :

| Réglage | Sens | Dans le manifeste |
|---|---|---|
| `maxSurge` | combien de copies **en plus** du nombre demandé, pendant la mise à jour | 1 |
| `maxUnavailable` | combien de copies **en moins** de prêtes, au plus | 0 |

Avec `maxSurge: 1` et `maxUnavailable: 0`, Kubernetes démarre une copie de la
nouvelle version, attend qu'elle soit **prête**, puis arrête une ancienne copie,
et recommence. Il y a toujours au moins quatre copies prêtes. La stratégie
`Recreate`, elle, arrête tout puis redémarre tout : elle sert quand deux
versions ne doivent jamais tourner ensemble, comme la base de données du
manifeste.

« Prête », c'est ce que dit la **sonde de disponibilité** (*readinessProbe*) :
Kubernetes appelle `/readyz` toutes les 2 s, et n'envoie du trafic à la copie
qu'une fois la réponse positive. Le chapitre III.4 détaillera les sondes.

![La mise à jour progressive, une copie à la fois ; puis la course entre l'arrêt d'une copie et la mise à jour des règles réseau des nœuds](mise-a-jour.svg)

## La course à l'arrêt

Reste l'autre bout : la copie qu'on arrête. Kubernetes fait **deux choses en
même temps** : il envoie `SIGTERM` au conteneur, et il retire la copie du
Service, ce qui doit se propager jusqu'aux règles réseau de **chaque nœud**
(chapitre II.1). Si l'application s'arrête avant que tous les nœuds aient
appris qu'il ne faut plus lui envoyer de requêtes, celles qui arrivent encore
échouent. La boutique a été écrite pour cela : sur `SIGTERM`, elle continue de
servir pendant `DELAI_ARRET` avant de s'arrêter. Reste à savoir combien de
temps suffit.

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique en quatre copies, lance un
pod client qui l'appelle en continu (une quinzaine de requêtes par seconde
pendant 45 s), et la fait passer de 0.1.0 à 0.2.0. Trois essais :

- **A, sans précaution** : pas de sonde, arrêt immédiat (`DELAI_ARRET=0`) ;
- **B** : la sonde `/readyz`, et 5 s d'arrêt propre (la valeur par défaut de la
  boutique) ;
- **C** : la sonde, et 15 s d'arrêt propre.

Sortie complète : [`resultats.txt`](resultats.txt). Le script dure 5 à
6 minutes.

```text
== A. Sans précaution : pas de sonde, arrêt immédiat
mise à jour terminée en 2 s
requêtes : 574, erreurs : 2, servies en 0.1.0 : 84, en 0.2.0 : 488
erreurs, en secondes depuis le début de la mise à jour (fin à 3 s) :
  +3 s : 1 erreur(s)
  +4 s : 1 erreur(s)
types d'erreur :
  2 Connection timed out after 1001 milliseconds

== B. Avec précaution : sonde /readyz, arrêt propre de 5 s
mise à jour terminée en 4 s
requêtes : 569, erreurs : 4, servies en 0.1.0 : 95, en 0.2.0 : 470
erreurs, en secondes depuis le début de la mise à jour (fin à 4 s) :
  +1 s : 1 erreur(s)
  +2 s : 1 erreur(s)
  +4 s : 1 erreur(s)
  +5 s : 1 erreur(s)
types d'erreur :
  1 Connection timed out after 1001 milliseconds
  2 Connection timed out after 1002 milliseconds
  1 Failed to connect to boutique port <p>

== C. Avec précaution : sonde /readyz, arrêt propre de 15 s
mise à jour terminée en 4 s
requêtes : 604, erreurs : 0, servies en 0.1.0 : 116, en 0.2.0 : 488
```

Sur quatre passages du script, les résultats ont été constants :

| Essai | Erreurs, passage 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| A, sans précaution | 3 | 4 | 2 | 2 |
| B, sonde et 5 s d'arrêt | 5 | 4 | 4 | 4 |
| C, sonde et 15 s d'arrêt | **0** | **0** | **0** | **0** |

Et sans aucune mise à jour, le même client a passé 799 requêtes sans une
erreur : les échecs viennent bien du remplacement des copies.

Trois leçons :

- **Les erreurs sont rares, mais réelles.** Moins de 1 % des requêtes, et
  seulement pendant quelques secondes. Sur un site très fréquenté, c'est une
  poignée de clients mécontents à chaque déploiement.
- **5 s d'arrêt propre ne suffisent pas dans ce labo.** L'essai B n'est pas
  meilleur que l'essai A. Les erreurs sont des connexions qui n'aboutissent
  pas (`timed out`, `Failed to connect`) : des requêtes envoyées à une copie
  qui ne répond plus, parce que les règles réseau d'un nœud la désignent
  encore. Certaines erreurs tombent après la fin de la mise à jour (`+5 s`,
  fin à 4 s) : les règles ont du retard sur les copies. Le relevé ne dit pas
  quelle copie ne répondait pas à chaque erreur.
- **Avec 15 s, plus aucune erreur.** La copie qui s'arrête répond assez
  longtemps pour que plus aucun nœud ne lui envoie de requête. Le bon délai
  dépend du cluster ; il se mesure, comme ici, plutôt qu'il ne se devine.

> [!WARNING]
> Le délai d'arrêt propre doit rester inférieur au délai de grâce du pod
> (`terminationGracePeriodSeconds`, 30 s ici), après lequel Kubernetes envoie
> `SIGKILL`. Une application qui ne sait pas retarder son arrêt peut recevoir
> ce délai d'une **commande `preStop`** déclarée dans le pod, exécutée avant
> `SIGTERM` : par exemple une pause de quelques secondes.

Les manifestes de la boutique des chapitres suivants fixeront donc
`DELAI_ARRET` à 15 s. Celui de ce chapitre garde la valeur par défaut, 5 s,
pour l'essai B.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
   Les nombres d'erreurs de A et B varieront de quelques unités ; C devrait
   rester à 0.
2. Pendant une mise à jour, observer les deux ReplicaSets dans un second
   terminal : `kubectl -n boutique get rs -w`. Comment évoluent leurs nombres
   de copies ?
3. Passer `maxUnavailable` à 2 et `maxSurge` à 0, puis mettre à jour : combien
   de temps prend la mise à jour, et combien de copies restent prêtes au plus
   bas ?

La [page suivante](../retour/) traite des mises à jour qui tournent mal.
