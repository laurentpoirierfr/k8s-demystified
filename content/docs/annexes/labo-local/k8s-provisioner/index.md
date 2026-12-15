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
| ExternalDNS | des noms DNS pour les Services exposés | III.3 |
| Trivy Operator, Tetragon | vulnérabilités des images, surveillance à l'exécution | IV.4 |
| Velero | sauvegarde et restauration du cluster | (pas de chapitre) |

Le nœud `storage` est volontairement **hors du cluster** : Vault, le DNS du labo
et le serveur NFS y tournent comme des services du système, et survivent donc à
la reconstruction du cluster.

> [!NOTE]
> Le livre utilise k8s-provisioner à la version fixée dans
> [`versions.env`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/versions.env)
> (v2.6.0), et ne recopie pas son code : le script du livre le récupère depuis
> son dépôt. Les chiffres de cette page ont été relevés en créant le labo avec
> cette version, le 5 décembre 2026, avec VirtualBox 7.2 et Vagrant 2.4.

## Les prérequis

| Outil | Version | Rôle |
|---|---|---|
| VirtualBox | 7.0 ou plus | les machines virtuelles |
| Vagrant | 2.4 ou plus | les crée et les configure à partir d'un fichier |
| Go | 1.27 ou plus | `vagrant up` compile l'outil k8s-provisioner |
| kubectl | 1.37 ou plus | piloter le cluster |

Il faut aussi de la place : les quatre VM réclament ensemble **10 processeurs
et 23 Go de mémoire** (`vagrant/settings.yaml`) :

| VM | Processeurs | Mémoire | Rôle |
|---|---|---|---|
| `storage` | 2 | 3 Go | NFS, Vault, DNS du labo, Gitea, hors du cluster |
| `controlplane` | 4 | 10 Go | le control plane, Prometheus, Grafana… |
| `node01` | 2 | 6 Go | nœud de travail |
| `node02` | 2 | 4 Go | nœud de travail |

La taille de chaque VM s'ajuste dans ce fichier. Sur le poste de l'auteur
(64 Go), il restait 34 Go de libres une fois le labo démarré, avec les 19 Go
d'origine.

> [!NOTE]
> k8s-provisioner donne 6 Go à `controlplane`. Au chapitre III.4, cela n'a
> plus suffi : le nœud a manqué de mémoire, son serveur d'API a ralenti, et
> le planificateur comme d'autres contrôleurs, qui doivent renouveler un bail
> auprès de lui, se sont arrêtés en boucle. `labo/labo-complet.sh` lui donne
> donc **10 Go**, à chaque récupération du clone ; pour un labo déjà créé,
> `make labo-complet-redimensionne` applique le réglage et redémarre le nœud.

> [!WARNING]
> Sous Linux, VirtualBox installe un module du noyau (`vboxdrv`), et ses
> machines virtuelles cohabitent mal avec un autre hyperviseur **en marche**.
> Le module KVM simplement chargé n'a pas gêné VirtualBox 7.2 ; une machine
> virtuelle KVM démarrée, si. Arrêter les autres machines virtuelles avant de
> créer le labo.

## Le créer

Depuis la racine du dépôt du livre :

```bash
make labo-complet       # k8s-provisioner, vagrant up, MetalLB, kubeconfig
export KUBECONFIG=$HOME/.kube/config-k8s-lab  # $HOME, pas ~ : voir plus bas
kubectl get nodes
```

> [!TIP]
> `kubectl` répond « The connection to the server localhost:8080 was refused » ?
> Il n'a trouvé **aucun** kubeconfig et se rabat sur une adresse par défaut.
> Le cas classique : `KUBECONFIG` désigne un fichier qui n'existe pas. Sous
> **fish**, `export KUBECONFIG=~/.kube/…` garde le `~` tel quel, car fish ne le
> développe qu'en début de mot ; `$HOME` marche dans tous les shells.
> `echo $KUBECONFIG` le montre aussitôt.

Le script [`labo/labo-complet.sh`](https://github.com/laurentpoirierfr/k8s-demystified/blob/main/labo/labo-complet.sh)
enchaîne les étapes de la documentation du projet :

1. il clone k8s-provisioner à la version du livre, dans `labo/k8s-provisioner/`
   (ignoré par git) ;
2. il lance `vagrant up` dans `vagrant/` : création des quatre VM, puis
   installation de Kubernetes et de toute la plateforme. `vagrant up` compile
   d'abord l'outil en Go ; le script le fait avec `GOWORK=off`, car le
   `go.work` du livre engloberait le clone et ferait échouer la compilation
   (« current directory is contained in a module that is not one of the
   workspace modules ») ;
3. il active le mode promiscuité des cartes réseau des VM, dont MetalLB a
   besoin (`k8s-provisioner vbox promisc`) ;
4. il copie le kubeconfig d'administration du control plane dans
   `~/.kube/config-k8s-lab`, sans toucher à `~/.kube/config`.

Compter **une demi-heure environ** : 34 minutes pour la première création sur
le poste de l'auteur, téléchargement de l'image Debian compris. Le résultat
(relevé complet : [`resultats.txt`](resultats.txt)) :

```text
NAME           STATUS   VERSION   INTERNAL-IP     CONTAINER-RUNTIME
controlplane   Ready    v1.37.3   192.168.56.10   cri-o://1.37.5
node01         Ready    v1.37.3   192.168.56.11   cri-o://1.37.5
node02         Ready    v1.37.3   192.168.56.12   cri-o://1.37.5
```

et 77 pods répartis dans 20 espaces de noms, avant la moindre application.

Il reste une étape **à faire soi-même, avec `sudo`** : faire résoudre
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

> [!NOTE]
> Les deux lignes `resolvectl` règlent le DNS **jusqu'au prochain démarrage
> du poste** : après un redémarrage, `*.lab.internal` ne se résout plus, et
> il faut les relancer. Les certificats copiés, eux, restent. Les
> démonstrations du livre ne dépendent pas de ce réglage : elles interrogent
> directement le DNS du labo.

Ensuite :

```bash
make labo-complet-etat       # les nœuds
make labo-complet-horloges   # remet les VM à l'heure du poste
make labo-complet-arrete     # arrête les VM (vagrant halt)
make labo-complet-supprime   # les supprime (vagrant destroy)
```

> [!NOTE]
> Les VM règlent leur heure par les additions de VirtualBox, qui ne la
> remettent d'un coup qu'au-delà de **20 minutes** d'écart, et la
> rattrapent très lentement en deçà. Après une mise en veille du poste, les
> VM ont gardé deux minutes de retard pendant des heures : de quoi fausser
> une démonstration qui compare des heures (chapitre IV.6). `make
> labo-complet` règle le seuil à une seconde ; sur un labo déjà monté,
> `make labo-complet-horloges` fait le réglage, et affiche l'écart de
> chaque VM.

> [!WARNING]
> Recréer le labo (`supprime`, puis `make labo-complet`) génère de nouvelles
> autorités de certification : il faut alors refaire l'étape `sudo` ci-dessus
> et récupérer à nouveau le kubeconfig. La documentation de k8s-provisioner
> détaille ces cas, ainsi que la connexion à `kubectl` par Keycloak.

## Les interfaces web

Une fois l'étape `sudo` faite, le navigateur ouvre les interfaces du labo en
HTTPS, sans alerte de certificat. Tous les mots de passe sont générés à la
création et rangés dans **Vault** ; `make labo-complet-mdp` va les y lire,
sans les écrire nulle part.

| Interface | URL | Compte | Mot de passe |
|---|---|---|---|
| Grafana | <https://grafana.lab.internal/> | `admin` | `make labo-complet-mdp N=grafana` |
| Argo CD | <https://argocd.lab.internal/> | `admin` | `make labo-complet-mdp N=argocd` |
| Gitea | <https://gitea.lab.internal:3000/> | `labadmin` | `make labo-complet-mdp N=gitea` |
| Keycloak (console) | <https://keycloak.lab.internal/admin/> | `admin` | `make labo-complet-mdp N=keycloak` |
| Vault | <https://vault.lab.internal:8200/ui/> | jeton racine | `make labo-complet-mdp N=vault` |
| Prometheus | <https://prometheus.lab.internal/> | aucun | — |
| Alertmanager | <https://alertmanager.lab.internal/> | aucun | — |
| Kiali | <https://kiali.lab.internal/kiali/> | aucun (mode anonyme) | — |
| Connexion unique (Keycloak) | bouton « Keycloak » de Grafana, Argo CD, Gitea | `k8sadmin` | `make labo-complet-mdp N=sso` |

`make labo-complet-urls` affiche ce tableau et vérifie que chaque interface
répond. Grafana, Argo CD et Gitea acceptent aussi le compte unique de
Keycloak, `k8sadmin` (administrateur), ou `developer` (sans droits
d'administration, `N=developpeur`) : c'est la connexion par **SSO** (*single sign-on*), qu'un
cluster d'entreprise utilise plutôt qu'un compte par outil. Les comptes
`admin` de chaque outil restent là en secours, si Keycloak est en panne.

> [!NOTE]
> Vérifié le 5 décembre 2026 : chaque URL répond avec un certificat reconnu,
> et chaque compte du tableau ouvre une session (par l'API de l'outil). Les
> journaux, métriques et traces (Loki, Tempo) n'ont pas d'interface à eux : on
> les consulte dans Grafana.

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
