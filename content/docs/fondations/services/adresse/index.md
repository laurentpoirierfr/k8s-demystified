---
title: "II.5.1 Le Service, une adresse stable"
weight: 1
---

# II.5.1 Le Service, une adresse stable

## Une adresse qui ne bouge pas, une liste qui bouge

Chaque pod reçoit une adresse IP à sa création, et la perd à sa disparition.
Appeler un pod par son adresse, c'est donc appeler quelqu'un qui aura changé
de numéro demain. Le **Service** règle le problème en deux morceaux :

- **une adresse fixe**, la *ClusterIP*, attribuée à sa création et gardée
  jusqu'à sa suppression ;
- **une liste des pods** qui portent l'étiquette de son sélecteur, l'objet
  **EndpointSlice**, que Kubernetes tient à jour à chaque création, arrêt ou
  changement d'état d'un pod.

![Le client appelle le nom du Service ; le Service garde une adresse fixe et tient la liste des pods qui portent son étiquette ; seules les adresses prêtes reçoivent du trafic](service.svg)

Le manifeste du chapitre, [`boutique.yaml`](boutique.yaml), décrit le Service
de la boutique :

```yaml
apiVersion: v1
kind: Service
metadata:
  name: boutique
  namespace: boutique
spec:
  type: ClusterIP                 # le type par défaut : une adresse interne
  selector:
    app: boutique                 # les pods qui portent cette étiquette
  ports:
    - name: http
      port: 8080                  # le port du Service
      targetPort: http            # le port nommé des pods
```

Le Service ne connaît aucun pod par son nom : il ne connaît qu'une
**étiquette**. Tout pod qui la porte, et qui est prêt, reçoit du trafic ;
tout pod qui la perd sort de la liste.

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique (trois copies, la base, et
un pod `client` qui appelle la boutique de l'intérieur du cluster), puis
bouscule les pods et regarde la liste. Sortie complète :
[`resultats.txt`](resultats.txt).

**Une adresse stable** :

```text
  boutique   ClusterIP   10.105.103.215   8080
les pods :
  boutique-5b98fd9cf7-cwdmc   10.244.2.89
  boutique-5b98fd9cf7-ndx5l   10.244.1.42
  boutique-5b98fd9cf7-pcfqb   10.244.2.88
20 appels à http://boutique:8080/ ; réponses par pod :
  9 boutique-5b98fd9cf7-cwdmc
  6 boutique-5b98fd9cf7-ndx5l
  5 boutique-5b98fd9cf7-pcfqb
après suppression des trois pods, leurs remplaçants :
  boutique-5b98fd9cf7-5kmkn   10.244.1.44
  boutique-5b98fd9cf7-dbczn   10.244.2.90
  boutique-5b98fd9cf7-xvcs2   10.244.1.45
adresse du Service : 10.105.103.215
```

Le client appelle `http://boutique:8080/` : un nom, celui du Service (la page
suivante dit comment il se résout). Les trois copies répondent. Supprimées,
elles sont remplacées par trois pods aux adresses neuves ; l'adresse du Service,
elle, n'a pas bougé, et le client n'a rien à changer.

**La liste suit les copies** :

```text
5 adresse(s) prête(s) dans la liste, en 561 ms
  boutique-5b98fd9cf7-2mqzt    10.244.1.46   prêt=true
  boutique-5b98fd9cf7-5kmkn    10.244.1.44   prêt=true
  boutique-5b98fd9cf7-dbczn    10.244.2.90   prêt=true
  boutique-5b98fd9cf7-qc8q2    10.244.2.91   prêt=true
  boutique-5b98fd9cf7-xvcs2    10.244.1.45   prêt=true
```

Passer de trois à cinq copies ajoute deux adresses à la liste, dès que les
nouveaux pods sont prêts : 0,6 s ici. Personne n'a touché au Service.

**Une étiquette retirée** :

```text
étiquette de boutique-5b98fd9cf7-2mqzt : app=en-quarantaine
pods de l'espace de noms : 6
adresses dans la liste : 5
  boutique-5b98fd9cf7-2mqzt : sorti de la liste, mais toujours en marche
```

Le pod dont on a changé l'étiquette sort de la liste : il ne reçoit plus de
trafic. Il n'appartient plus non plus au Deployment, dont le sélecteur est le
même : le ReplicaSet voit une copie de moins, et en crée une sixième. Le pod
isolé reste en marche, à disposition pour l'examiner. C'est une technique
de dépannage connue : on **met en quarantaine** un pod suspect sans l'arrêter.

**Des pods non prêts** : on arrête la base ; la sonde `/readyz` de chaque copie
répond alors 503.

```text
0 adresse(s) prête(s) dans la liste, en 1854 ms
  boutique-5b98fd9cf7-5kmkn    10.244.1.44   prêt=false
  boutique-5b98fd9cf7-dbczn    10.244.2.90   prêt=false
  boutique-5b98fd9cf7-f5ksz    10.244.2.92   prêt=false
  boutique-5b98fd9cf7-qc8q2    10.244.2.91   prêt=false
  boutique-5b98fd9cf7-xvcs2    10.244.1.45   prêt=false
20 appels pendant la panne de la base :
  1 Connection timed out after 1001 milliseconds
  6 Connection timed out after 1002 milliseconds
  13 Failed to connect to boutique port <p>
5 adresse(s) prête(s) dans la liste, en 3370 ms
20 appels une fois la base revenue :
  4 boutique-5b98fd9cf7-5kmkn
  5 boutique-5b98fd9cf7-f5ksz
  4 boutique-5b98fd9cf7-qc8q2
  7 boutique-5b98fd9cf7-xvcs2
```

Les pods non prêts **restent dans la liste**, marqués `ready=false` : ils
existent, mais ne reçoivent plus rien. Sans aucune adresse prête, le Service
refuse les connexions. Une fois la base revenue, les sondes repassent au vert
et le trafic reprend, sans intervention.

Pendant la panne, une partie des appels échoue aussitôt (`Failed to connect`),
les autres au bout d'une seconde (`timed out`). Ce n'est pas un hasard : le
nœud répond à un appel refusé par un message ICMP, et le noyau Linux limite ce
genre de message. Relevé à part, appel par appel : les six premiers refus
partent aussitôt, puis il n'en part plus qu'un par seconde ; les appels qui
tombent entre deux attendent leur délai d'une seconde (réglages du nœud :
`icmp_ratelimit=1000`, en millisecondes).

> [!TIP]
> Un Service qui ne répond pas ? Avant toute chose, regarder sa liste :
> `kubectl get endpointslice -l kubernetes.io/service-name=boutique`. Vide :
> le sélecteur ne désigne aucun pod (une faute de frappe dans une étiquette).
> Pleine d'adresses non prêtes : les pods existent, mais leur sonde échoue.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Après `kubectl apply -f boutique.yaml`, changer le sélecteur du Service en
   `app: boutiqe` (une faute de frappe), avec `kubectl edit service boutique`.
   Que contient la liste ? Que répond `curl http://boutique:8080/` depuis le pod
   `client` ?
3. Mettre un pod en quarantaine (`kubectl label pod … app=en-quarantaine
   --overwrite`), attendre son remplaçant, puis lui rendre son étiquette
   (`app=boutique`). Combien de pods le ReplicaSet garde-t-il, et lequel ?

La [page suivante](../dns/) explique comment `boutique` devient une adresse.
