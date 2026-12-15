---
title: "D.1 La configuration et les images"
weight: 1
---

# D.1 La configuration et les images

Le script [`demo.sh`](demo.sh) montre les quatre pièges de cette page dans
le **labo complet**. Sortie complète : [`resultats.txt`](resultats.txt).

## « Un Secret est chiffré »

La boutique garde sa clé d'API de paiement (factice) dans un Secret,
[`secret.yaml`](secret.yaml).

```text
== 1. Un Secret n'est pas chiffré
$ kubectl get secret paiement -n pieges -o jsonpath='{.data.cle-api}' ; \
    echo
c2tfZXNzYWlfZmFjdGljZV80MjQy
$ kubectl get secret paiement -n pieges -o jsonpath='{.data.cle-api}' | \
    base64 -d ; echo
sk_essai_factice_4242
```

Le base64 est un **encodage**, pas un chiffrement : n'importe qui peut le
défaire, sans clé. Quiconque a le droit `get` sur les Secrets de l'espace
de noms lit la clé ; dans etcd, elle est en clair, sauf si le chiffrement
au repos a été configuré sur le serveur d'API.

**À faire** : réserver par RBAC la lecture des Secrets à ceux qui en ont
besoin (chapitre [IV.4](../../../exploitation/securite/)), ne jamais les
commiter dans git, et garder la valeur d'origine dans un coffre (chapitre
[V.5](../../../industrialisation/external-secrets/)).

## « Changer la ConfigMap change la configuration »

Le pod `vitrine` ([`reglages.yaml`](reglages.yaml)) lit la même ConfigMap
de deux façons : en variable d'environnement, et en fichier.

```text
== 2. Une ConfigMap changée
$ kubectl patch configmap reglages -n pieges -p \
    '{"data":{"DEVISE":"USD"}}'
configmap/reglages patched
  le fichier /reglages/DEVISE passe à USD en 2 s
$ kubectl exec vitrine -n pieges -- cat /reglages/DEVISE ; echo
USD
$ kubectl exec vitrine -n pieges -- printenv DEVISE
EUR
```

Le fichier suit, la variable non : une variable d'environnement est lue
**une fois**, au démarrage du conteneur. Le fichier est mis à jour par le
kubelet, ici en quelques secondes ; selon son réglage, cela peut prendre
une minute ou plus. Et l'application doit encore relire le fichier.

**À faire** : redémarrer les pods après un changement
(`kubectl rollout restart`), ou faire changer le gabarit du pod quand la
configuration change : une annotation `checksum/config` avec Helm, un nom
de ConfigMap suffixé par Kustomize (chapitre
[V.1](../../../industrialisation/helm-kustomize/)).

## « `yes` et `1.10` sont des textes »

[`yaml-piege.yaml`](yaml-piege.yaml) écrit deux réglages sans guillemets.

```text
== 3. YAML : yes et 1.10
$ kubectl apply -f yaml-piege.yaml
Error from server (BadRequest): error when creating "yaml-piege.yaml":
ConfigMap in version "v1" cannot be handled as a ConfigMap: json: cannot
unmarshal bool into Go struct field ConfigMap.data of type string
avec yes entre guillemets, c'est le tour de 1.10 :
$ kubectl apply -f options.yaml
Error from server (BadRequest): error when creating "options.yaml": ConfigMap
in version "v1" cannot be handled as a ConfigMap: json: cannot unmarshal number
into Go struct field ConfigMap.data of type string
les deux entre guillemets :
$ kubectl apply -f options.yaml
configmap/options created
$ kubectl get configmap options -n pieges -o jsonpath='{.data}' ; echo
{"PAIEMENT_3DS":"yes","VERSION_API":"1.10"}
```

Pour YAML, `yes` est un booléen (comme `no`, `on`, `off`), et `1.10` un
nombre, qui deviendrait `1.1`. Une ConfigMap n'accepte que des textes :
l'erreur est franche. Ailleurs, la même confusion passe sans bruit : une
valeur Helm `version: 1.10` devient `1.1` dans le gabarit.

**À faire** : mettre entre guillemets toute valeur qui doit rester un
texte : versions, codes, `"yes"`, `"no"`, `"0123"`.

## « `busybox`, c'est une image »

```text
== 4. Une image sans tag
$ kubectl get pods court fige -n pieges -o \
    custom-columns='POD:.metadata.name,IMAGE:.spec.containers[0].image,PULL:.s \
    pec.containers[0].imagePullPolicy'
POD     IMAGE                            PULL
court   busybox                          Always
fige    docker.io/library/busybox:1.37   IfNotPresent
$ kubectl get pod court -n pieges -o \
    jsonpath='{.status.containerStatuses[0].imageID}' | cut -c1-72 ; echo
docker.io/library/busybox@sha256:60b3536cdae28c42a469bc8291dbedbf721fee7
```

Un nom d'image sans registre ni tag est complété : `busybox` veut dire
`docker.io/library/busybox:latest`. Et `latest` change la politique de
téléchargement : `Always`, l'image est redemandée au registre à chaque
démarrage de conteneur. `latest` n'est pas « la dernière version » : c'est
le tag que l'auteur a bien voulu déplacer, et deux nœuds peuvent faire
tourner deux images différentes sous le même nom. Seule l'**empreinte**
(`@sha256:…`) désigne un contenu exact.

**À faire** : toujours un registre et un tag de version
(`docker.io/library/busybox:1.37`), et, pour ce qui doit être figé,
l'empreinte (chapitre [I.2](../../../pourquoi/docker/)).

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Monter la ConfigMap avec `subPath: DEVISE` au lieu du dossier entier.
   Le fichier suit-il encore les changements ?
3. Dans [`yaml-piege.yaml`](yaml-piege.yaml), remplacer `yes` par `non` :
   l'erreur disparaît-elle ? Et avec `off` ?
