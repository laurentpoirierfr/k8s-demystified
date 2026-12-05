---
title: "C.2 Le labo complet : k8s-provisioner"
weight: 2
---

# C.2 Le labo complet : k8s-provisioner

## Un vrai cluster, et la plateforme autour

[k8s-provisioner](https://github.com/gilmararaujo/k8s-provisioner) monte sur
le poste un cluster comparable à ceux des entreprises : quatre machines
virtuelles Debian, un Kubernetes installé par **kubeadm** (l'outil officiel),
et autour de lui la plateforme qu'une équipe d'exploitation installerait.
C'est le labo des parties III à V : chaque outil qu'il installe a son chapitre.

![Le labo complet : quatre VM VirtualBox sur 192.168.56.0/24 ; storage hors du cluster (NFS, Vault, DNS), controlplane et deux workers ; adresses LoadBalancer de .200 à .250](labo-complet.svg)

| Installé par k8s-provisioner | Rôle | Dans le livre |
|---|---|---|
| CRI-O, Calico | moteur de conteneurs, réseau des pods et `NetworkPolicy` | IV.4 |
| MetalLB | de vraies adresses pour les Services `LoadBalancer` | III.3 |
| Serveur NFS et provisionnement dynamique | des volumes partagés entre les nœuds | III.2, III.6 |
| Metrics Server, HPA, VPA, KEDA | mise à l'échelle automatique | III.5 |
| Prometheus, Grafana, Loki, Tempo | métriques, journaux, traces | IV.3 |
| Keycloak (OIDC), RBAC | qui peut faire quoi sur le cluster | IV.4 |
| Istio, Kiali | maillage de services, mTLS | IV.5 |
| cert-manager | certificats TLS | III.7 |
| Gitea, Argo CD | CI/CD et déploiement GitOps | V.3 |
| Vault et son opérateur | les secrets hors du cluster | V.5 |

Le nœud `storage` est volontairement **hors du cluster** : Vault, le DNS du labo
et le serveur NFS y tournent comme des services du système, et survivent donc à
la reconstruction du cluster.

> [!NOTE]
> Le livre utilise k8s-provisioner à la version fixée dans
> [`versions.env`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/versions.env)
> (v2.6.0), et ne recopie pas son code : le script du livre le récupère depuis
> son dépôt. La description ci-dessous suit la documentation de cette version ;
> les chapitres qui s'en servent donneront leurs résultats mesurés.

## Les prérequis

| Outil | Version | Rôle |
|---|---|---|
| VirtualBox | 7.0 ou plus | les machines virtuelles |
| Vagrant | 2.4 ou plus | les crée et les configure à partir d'un fichier |
| Go | 1.27 ou plus | `vagrant up` compile l'outil k8s-provisioner |
| kubectl | 1.37 ou plus | piloter le cluster |

Il faut aussi de la place : les quatre VM réclament ensemble **9 processeurs et
20 Go de mémoire** (`vagrant/settings.yaml`), dont 8 Go pour `node01`. La
taille de chaque VM s'ajuste dans ce fichier.

> [!WARNING]
> Sous Linux, VirtualBox installe un module du noyau, et ses machines
> virtuelles cohabitent mal avec d'autres hyperviseurs actifs (KVM). Vérifier,
> avant d'installer, qu'aucune autre virtualisation ne tourne.

## Le créer

Depuis la racine du dépôt du livre :

```bash
make labo-complet       # k8s-provisioner, vagrant up, MetalLB, kubeconfig
export KUBECONFIG=~/.kube/config-k8s-lab
kubectl get nodes
```

Le script [`labo/labo-complet.sh`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/labo/labo-complet.sh)
enchaîne les étapes de la documentation du projet :

1. il clone k8s-provisioner à la version du livre, dans `labo/k8s-provisioner/`
   (ignoré par git) ;
2. il lance `vagrant up` dans `vagrant/` : création des quatre VM, puis
   installation de Kubernetes et de toute la plateforme ;
3. il active le mode promiscuité des cartes réseau des VM, dont MetalLB a
   besoin (`k8s-provisioner vbox promisc`) ;
4. il copie le kubeconfig d'administration du control plane dans
   `~/.kube/config-k8s-lab`, sans toucher à `~/.kube/config`.

Il reste une étape **à faire soi-même, avec `sudo`**, une fois : faire résoudre
le domaine du labo (`lab.internal`) par le DNS du nœud `storage`, et faire
confiance aux deux autorités de certification du labo, pour ouvrir Grafana,
Argo CD ou Keycloak en HTTPS sans alerte. `vagrant up` affiche les commandes
exactes à la fin ; sous Linux, depuis `labo/k8s-provisioner/vagrant/` :

```bash
sudo resolvectl dns vboxnet0 192.168.56.20
sudo resolvectl domain vboxnet0 '~lab.internal'
sudo cp certs/*.crt /usr/local/share/ca-certificates/
sudo update-ca-certificates
```

Ensuite :

```bash
make labo-complet-etat       # les nœuds
make labo-complet-arrete     # arrête les VM (vagrant halt)
make labo-complet-supprime   # les supprime (vagrant destroy)
```

> [!WARNING]
> Recréer le labo (`supprime`, puis `make labo-complet`) génère de nouvelles
> autorités de certification : il faut alors refaire l'étape `sudo` ci-dessus
> et récupérer à nouveau le kubeconfig. La documentation de k8s-provisioner
> détaille ces cas, ainsi que la connexion à `kubectl` par Keycloak.

## Un labo, pas une production

k8s-provisioner est conçu pour apprendre. Sa documentation liste ses choix de
sécurité acceptés pour un labo (autorités de certification locales, données de
Keycloak non chiffrées sur NFS, pas de sauvegarde logique de PostgreSQL) et ce
qu'il faudrait durcir pour une production. C'est d'ailleurs une bonne lecture :
elle montre, composant par composant, ce qui sépare un labo d'un cluster
d'entreprise.

## Exercice

Une fois le labo créé :

1. `kubectl get nodes -o wide` : quel moteur de conteneurs les nœuds
   annoncent-ils ? Comparer avec le labo léger (C.1).
2. `kubectl get pods -A | wc -l`, puis `kubectl get namespaces` : combien de
   pods la plateforme fait-elle tourner avant la moindre application ?
3. Créer un Service `LoadBalancer` (`kubectl create service loadbalancer essai
   --tcp=80:8080`) : quelle adresse reçoit-il, et d'où vient-elle ?

La [page suivante](../choisir/) compare les façons de monter un labo.
