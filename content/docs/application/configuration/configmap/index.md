---
title: "III.1.1 La configuration hors de l'image"
weight: 1
---

# III.1.1 La configuration hors de l'image

## Le ConfigMap

Un **ConfigMap** est un objet qui ne contient que des données : des paires
clé-valeur. Une valeur peut être courte (`PGHOST: postgres`) ou être le
contenu entier d'un fichier. Celui de la boutique,
[`config.yaml`](config.yaml) :

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: boutique-config
  namespace: boutique
data:
  PGHOST: postgres                # des paires clé-valeur…
  PGUSER: postgres
  DELAI_ARRET: 5s
  bandeau.txt: |                  # … ou le contenu d'un fichier
    Livraison offerte dès 50 €
```

Un pod le reçoit de trois façons, toutes dans
[`boutique.yaml`](boutique.yaml) :

```yaml
          envFrom:
            - configMapRef:       # toutes les clés, en variables
                name: boutique-config
          volumeMounts:
            - name: config        # tout le ConfigMap, un fichier par clé
              mountPath: /config
            - name: config        # une seule clé, par subPath
              mountPath: /sous-chemin/bandeau.txt
              subPath: bandeau.txt
      volumes:
        - name: config
          configMap:
            name: boutique-config
```

La boutique lit ses variables ; une **vitrine** (un petit conteneur
`busybox`, qui a un shell, contrairement à l'image de la boutique) reçoit les
trois, pour qu'on puisse regarder ce que voit un conteneur.

![Un ConfigMap entre dans un pod par trois chemins : variables, volume, fichier par subPath ; seul le volume suit les changements](configmap.svg)

## La démonstration

Le script [`demo.sh`](demo.sh) installe la boutique dans le **labo complet**,
puis modifie le ConfigMap trois fois et relève, chaque seconde, ce que voit la
vitrine. Sortie complète : [`resultats.txt`](resultats.txt). Il dure 4 à
5 minutes.

**Le ConfigMap, vu d'un conteneur** :

```text
  DELAI_ARRET=5s
  PGHOST=postgres
  PGUSER=postgres
  fichiers de /config : DELAI_ARRET PGHOST PGUSER bandeau.txt
boutique : 2 copie(s) prête(s), base trouvée par PGHOST
```

Chaque clé devient une variable d'environnement, et un fichier du même nom
dans `/config`. La boutique trouve sa base par `PGHOST` : l'image n'a pas
changé, seule sa configuration vient d'ailleurs.

**On modifie le ConfigMap** (le bandeau, et `DELAI_ARRET`) :

```text
modification 1 (bandeau à 40 €, DELAI_ARRET=10s) : fichier à jour en 76 s
modification 2 (bandeau à 30 €, DELAI_ARRET=20s) : fichier à jour en 82 s
modification 3 (bandeau à 20 €, DELAI_ARRET=30s) : fichier à jour en 84 s
après les trois modifications :
  variable DELAI_ARRET          : 5s
  fichier /config/bandeau.txt   : Livraison offerte dès 20 €
  fichier monté par subPath     : Livraison offerte dès 50 €
```

Trois chemins, trois comportements :

- **le fichier monté** finit par changer, mais **pas tout de suite** : 76 à
  84 s ici. Le kubelet de chaque nœud repasse sur ses pods une fois par minute
  (réglage `syncFrequency`, 1 min dans le labo) et met alors leurs volumes à
  jour. La documentation de Kubernetes annonce ce délai : la période de
  synchronisation du kubelet, plus celui de son cache ;
- **la variable** ne change **jamais** : l'environnement d'un processus est
  fixé à son démarrage, et Kubernetes n'y touche plus ;
- **le fichier monté par `subPath`** ne change jamais non plus : c'est une
  copie faite au démarrage, que le kubelet ne suit pas.

**Après un redémarrage des pods** (`kubectl rollout restart`) :

```text
  variable DELAI_ARRET          : 30s
  fichier /config/bandeau.txt   : Livraison offerte dès 20 €
  fichier monté par subPath     : Livraison offerte dès 20 €
```

Les nouveaux pods lisent tout au démarrage : tout est à jour.

> [!WARNING]
> Modifier un ConfigMap ne prévient aucune application. Un fichier monté
> change sous ses pieds une minute plus tard, une variable jamais. Pour une
> application qui relit ses fichiers (un serveur web qui recharge sa
> configuration), le volume suffit ; pour toutes les autres, il faut
> redémarrer les pods, et la [page III.1.3](../changement/) montre comment le
> faire sans y penser.

## Exercice

1. Lancer [`demo.sh`](demo.sh) et comparer avec [`resultats.txt`](resultats.txt).
2. Après `kubectl apply -f boutique.yaml -f config.yaml`, regarder le dossier
   `/config` de la vitrine avec `ls -la`. Que sont `..data` et les liens
   symboliques ? Comment le kubelet s'en sert-il pour changer tous les
   fichiers d'un coup ?
3. Supprimer le ConfigMap, puis redémarrer la vitrine. Dans quel état reste
   son pod, et que dit `kubectl describe` ?

La [page suivante](../secret/) passe au mot de passe de la base.
