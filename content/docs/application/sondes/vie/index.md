---
title: "III.4.1 Vivant ou bloqué : la sonde liveness"
weight: 1
---

# III.4.1 Vivant ou bloqué : la sonde liveness

## « Running » ne veut pas dire « répond »

Le kubelet surveille chaque conteneur de son nœud, mais, sans autre consigne,
il ne sait qu'une chose : le **processus tourne-t-il encore ?** S'il s'arrête,
le kubelet le relance (c'est la `restartPolicy` du pod, vue au chapitre II.3).
S'il tourne mais ne répond plus, le kubelet n'en sait rien. Une boucle infinie,
un verrou jamais rendu, un pool de connexions épuisé : le pod reste `Running`,
et la boutique ne sert plus personne.

Une **sonde** (*probe*) est une question que le kubelet pose au conteneur, à
intervalle régulier. Il y en a trois, chacune avec sa question et sa réponse
en cas d'échec :

![Les trois sondes : startup (as-tu fini de démarrer ?), liveness (es-tu vivant ?) et readiness (peux-tu servir ?) ; les deux premières redémarrent le conteneur, la troisième le retire des Services](sondes.svg)

La boutique répond à deux adresses, écrites pour cela :

- `/healthz` : le **processus** va-t-il bien ? 200 une fois initialisé, sans
  rien demander à personne, pas même à la base ;
- `/readyz` : peut-on lui **envoyer du trafic** ? 200 si elle a démarré, ne
  s'arrête pas, et joint PostgreSQL en moins d'une seconde.

La configuration du chapitre ([`boutique.yaml`](../boutique.yaml)) pose les
trois sondes :

```yaml
          livenessProbe:          # vivant ? sinon, le conteneur est redémarré
            httpGet:
              path: /healthz
              port: 8080
            periodSeconds: 5
            timeoutSeconds: 1
            failureThreshold: 3   # 3 échecs de suite : environ 15 s
          readinessProbe:         # prêt ? sinon, retiré des Services
            httpGet:
              path: /readyz
              port: 8080
            periodSeconds: 5
            failureThreshold: 1
```

Une sonde **échoue** si la réponse n'arrive pas dans `timeoutSeconds`, ou si
son code n'est pas entre 200 et 399. Elle est posée toutes les
`periodSeconds`, et son verdict ne change qu'après `failureThreshold` échecs
de suite (ou `successThreshold` réussites). Outre `httpGet`, une sonde peut
ouvrir une connexion TCP (`tcpSocket`), appeler un service gRPC (`grpc`), ou
lancer une commande dans le conteneur (`exec`).

## La démonstration

Pour bloquer la boutique à coup sûr, sa version 0.3.0 accepte une requête
`POST /panne`, si la variable `PANNES_SIMULEES` vaut `oui` : elle continue de
tourner, mais ne répond plus à **aucune** requête, sondes comprises. C'est le
comportement d'un processus coincé.

Le script [`demo.sh`](demo.sh) installe la boutique dans le **labo complet**,
bloque une copie sans sonde liveness, puis avec. Sortie complète :
[`resultats.txt`](resultats.txt).

**Sans sonde liveness** :

```text
== A. Sans sonde liveness
panne de boutique-85449c79-fsq5k : {"panne":"plus aucune réponse"}
  /healthz : code 000 (000 : pas de réponse en 3 s)
  +0 s : prête true, redémarrages 0, Running ; copies dans le Service : 2
  +30 s : prête false, redémarrages 0, Running ; copies dans le Service : 1
  +60 s : prête false, redémarrages 0, Running ; copies dans le Service : 1
  +90 s : prête false, redémarrages 0, Running ; copies dans le Service : 1
```

La copie bloquée ne répond plus (`000` : rien en 3 s), et pourtant elle reste
`Running`, **sans aucun redémarrage**, aussi longtemps qu'on veut attendre. La
sonde readiness fait sa part : à +0 s, elle n'a pas encore échoué ; ensuite,
elle la retire du Service, et les clients ne tombent plus sur elle. Mais la boutique tourne désormais sur **une seule
copie**, et personne ne la réparera : il faudra qu'un humain s'en aperçoive.

**Avec la sonde liveness** :

```text
== B. Avec la sonde liveness
panne de boutique-6d577bc788-9b5tr : {"panne":"plus aucune réponse"}
  redémarré à +21 s, de nouveau prêt à +22 s
  prête true, redémarrages 1, Running ; copies dans le Service : 2
les événements du pod :
  Unhealthy Liveness probe failed: context deadline exceeded
  Killing Container boutique failed liveness probe, will be restarted
  Unhealthy Readiness probe failed: context deadline exceeded
  Unhealthy Readiness probe failed: HTTP probe failed with statuscode: 503
```

Trois échecs de suite, et le kubelet **tue le conteneur** et le relance, dans
le même pod, sur le même nœud : **21 s** après la panne, à chacun des trois
passages du script. C'est l'attente de la première sonde, trois sondes de
5 s en 5 s, puis l'arrêt du conteneur. La panne de la boutique vivait en
mémoire : le redémarrage l'efface, et la copie revient d'elle-même dans le Service. Les
événements du pod racontent l'histoire : la sonde liveness échoue (le délai
d'une seconde est dépassé), le kubelet tue le conteneur, puis la readiness
échoue le temps du redémarrage.

> [!NOTE]
> Redémarrer ne répare que ce que le redémarrage efface : un état en mémoire,
> une connexion bloquée. Une configuration fausse ou une base absente
> survivent au redémarrage ; la sonde liveness ne fera alors que tuer le
> conteneur en boucle, comme le montre la [page III.4.3](../piege/).

## Ce que coûte une sonde

Une sonde est une requête comme une autre, toutes les 5 s, sur chaque copie.
Elle doit donc être **légère** : `/healthz` ne fait aucun calcul, et ne touche
pas à la base. Le délai d'une seconde (`timeoutSeconds`) est court exprès :
une boutique qui met plus d'une seconde à dire qu'elle va bien ne va pas bien.
Le temps de réaction se règle par le produit `periodSeconds ×
failureThreshold` : plus court, la panne dure moins ; trop court, un
ralentissement passager (un ramasse-miettes, un nœud chargé) déclenche un
redémarrage inutile.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Passer `failureThreshold` de la sonde liveness à 1. Combien de temps dure
   la panne ? Quel risque prend-on ?
3. Une sonde `exec` qui lance `cat /tmp/vivant` : que dit-elle de la
   boutique ? Pourquoi ne convient-elle pas à une image distroless ?

La [page suivante](../demarrage/) donne à la boutique un démarrage lent.
