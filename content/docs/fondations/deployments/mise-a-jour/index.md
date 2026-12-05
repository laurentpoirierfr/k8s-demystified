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
- **B, la sonde seule** : la sonde `/readyz`, mais un arrêt immédiat ;
- **C, la sonde et l'arrêt propre** : la sonde, et 5 s d'arrêt propre (la
  valeur par défaut de la boutique).

Sortie complète : [`resultats.txt`](resultats.txt). Le script dure environ
4 minutes.

```text
== A. Sans précaution : pas de sonde, arrêt immédiat
mise à jour terminée en 2 s
requêtes : 716, erreurs : 2, servies en 0.1.0 : 99, en 0.2.0 : 615
erreurs, en secondes depuis le début de la mise à jour (fin à 2 s) :
  +2 s : 1 erreur(s)
  +3 s : 1 erreur(s)
types d'erreur :
  2 Connection timed out after 1002 milliseconds

== B. La sonde seule : sonde /readyz, arrêt immédiat
mise à jour terminée en 4 s
requêtes : 704, erreurs : 5, servies en 0.1.0 : 126, en 0.2.0 : 573
erreurs, en secondes depuis le début de la mise à jour (fin à 5 s) :
  +1 s : 1 erreur(s)
  +3 s : 1 erreur(s)
  +4 s : 1 erreur(s)
  +6 s : 1 erreur(s)
  +12 s : 1 erreur(s)
types d'erreur :
  3 Connection timed out after 1002 milliseconds
  2 Failed to connect to boutique port <p>

== C. La sonde et l'arrêt propre : sonde /readyz, 5 s d'arrêt propre
mise à jour terminée en 2 s
requêtes : 750, erreurs : 0, servies en 0.1.0 : 129, en 0.2.0 : 621
```

Sur quatre passages du script, les résultats ont été constants :

| Essai | Erreurs, passage 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| A, sans précaution | 2 | 3 | 3 | 3 |
| B, la sonde seule | 5 | 2 | 4 | 5 |
| C, la sonde et 5 s d'arrêt propre | **0** | **0** | **0** | **0** |

Et sans aucune mise à jour, le même client a passé 799 requêtes sans une
erreur : les échecs viennent bien du remplacement des copies.

Trois leçons :

- **Les erreurs sont rares, mais réelles.** Moins de 1 % des requêtes, et
  seulement pendant quelques secondes. Sur un site très fréquenté, c'est une
  poignée de clients mécontents à chaque déploiement.
- **La sonde seule ne suffit pas.** L'essai B n'est pas meilleur que l'essai
  A. La sonde protège les copies **qui démarrent** : aucune ne reçoit de trafic
  avant d'être prête. Elle ne fait rien pour celles **qui s'arrêtent** : les
  erreurs sont des connexions qui n'aboutissent pas (`timed out`, `Failed to
  connect`), envoyées à une copie déjà partie. Quelques-unes tombent même
  plusieurs secondes après la fin de la mise à jour (+12 s ici, jusqu'à +33 s
  au quatrième passage) ; le relevé ne dit pas d'où elles viennent, mais elles
  n'apparaissent qu'avec l'arrêt immédiat.
- **Avec 5 s d'arrêt propre, plus aucune erreur.** La copie qui s'arrête
  répond encore le temps que tous les nœuds cessent de lui envoyer des
  requêtes : moins d'une seconde dans ce labo (le chapitre II.5 le mesurera).
  5 s laissent donc une bonne marge ; un cluster chargé peut demander plus, et
  le bon délai se mesure, comme ici, plutôt qu'il ne se devine.

> [!NOTE]
> Une première version de ce chapitre concluait que 5 s ne suffisaient pas.
> C'était faux : le script de l'époque ajoutait `DELAI_ARRET=0` à la main
> pour l'essai A (`kubectl patch`), puis revenait au manifeste par `kubectl
> apply` pour l'essai B. Or `apply` ne retire que ce qu'il a lui-même posé
> ([chapitre II.2](../../declaratif/ecart/)) : la variable est restée, et
> l'essai B tournait sans arrêt propre. Le script fixe maintenant
> `DELAI_ARRET` explicitement à chaque essai.

> [!WARNING]
> Le délai d'arrêt propre doit rester inférieur au délai de grâce du pod
> (`terminationGracePeriodSeconds`, 30 s ici), après lequel Kubernetes envoie
> `SIGKILL`. Une application qui ne sait pas retarder son arrêt peut recevoir
> ce délai d'une **commande `preStop`** déclarée dans le pod, exécutée avant
> `SIGTERM` : par exemple une pause de quelques secondes.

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
