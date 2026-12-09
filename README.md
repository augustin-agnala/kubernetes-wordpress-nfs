# WordPress sur Kubernetes avec stockage NFS

WordPress en trois tiers (Apache, PHP-FPM, MariaDB) sur un cluster kubeadm de trois nœuds, avec des volumes persistants servis par un serveur NFS, en PV statiques ou en provisionnement dynamique.

![Kubernetes](https://img.shields.io/badge/Kubernetes-1.30%20kubeadm-1f2937) ![Kustomize](https://img.shields.io/badge/Kustomize-overlays-1f2937) ![NFS](https://img.shields.io/badge/NFSv4.1-PV%20statiques%20%2B%20nfs--subdir-1f2937) ![Docker](https://img.shields.io/badge/Docker-Alpine%20images-1f2937) ![Vagrant](https://img.shields.io/badge/Vagrant-4%20VM-1f2937)

![Architecture](docs/diagrams/architecture.svg)

> **English summary.** Three custom Alpine-based images (MariaDB, PHP-FPM with WordPress, Apache as FastCGI front end) run with Docker Compose, then on a kubeadm 1.30 cluster (one control plane, two workers, Flannel) built with Vagrant. Persistent data lives on a dedicated NFS server, either as static PersistentVolumes bound with `claimRef` or through dynamic provisioning (`nfs-subdir-external-provisioner`, `nfs-client` StorageClass). Manifests are organised with Kustomize (base, two overlays, one component); secrets are generated from an ignored local file.

## Vue d'ensemble

Projet du cycle ingénieur ESEO (option Cloud, Systèmes et Sécurité, novembre 2025), réalisé à deux, puis repris et complété. Deux volets : des images construites sans image MariaDB ou WordPress officielle, assemblées avec Docker Compose ; puis un cluster multi-nœuds qui héberge l'application avec un stockage persistant partagé sur NFS, choix documentés (modes d'accès, politique de récupération, statique ou dynamique, risques). Labo : quatre VM Debian 12 (un serveur NFS, un plan de contrôle, deux workers).

## Points clés

- **Images maison** Alpine 3.20 : MariaDB initialisée par un entrypoint, PHP-FPM qui recopie WordPress sur le volume partagé au premier démarrage (avec verrou contre la copie concurrente), Apache en frontal FastCGI.
- **Deux modes de stockage NFS** interchangeables par overlay Kustomize : PV statiques liés par `claimRef`, ou provisionnement dynamique nfs-subdir.
- **MariaDB en StatefulSet** avec son propre volume `ReadWriteOnce`.
- **NetworkPolicy** limitées aux flux utiles, refus par défaut.
- **Aucun secret versionné** : Secret généré par Kustomize depuis un fichier ignoré, `wp-config.php` sans mot de passe.
- **Labo reproductible** : Vagrantfile des quatre VM et scripts d'installation du cluster et du serveur NFS.

## Architecture

**Flux applicatif** (schéma ci-dessus) : le Service `web` (NodePort 30080, ou un Ingress si un contrôleur ingress-nginx est installé) envoie vers deux pods Apache. Apache sert les fichiers statiques depuis le volume partagé, monté en lecture seule, et transmet les scripts PHP au Service `phpfpm` en FastCGI. PHP-FPM parle à MariaDB par son Service headless. Un init container fait attendre PHP-FPM tant que la base ne répond pas.

**Stockage.** Décision : NFS pour les fichiers de WordPress, écrits par PHP-FPM et lus par Apache depuis des pods répartis sur plusieurs nœuds (volume `ReadWriteMany`). MariaDB a son propre volume `ReadWriteOnce`, déclaré dans le `volumeClaimTemplates` du StatefulSet. Les deux overlays ne diffèrent que par la façon de relier ces PVC à l'export :

![Stockage statique et dynamique](docs/diagrams/stockage-statique-dynamique.svg)

| | `static-nfs` | `dynamic-nfs` |
|---|---|---|
| Création du PV | à la main (`pv-nfs.yaml`) | par le provisionneur, à chaque PVC |
| Liaison | `claimRef` : chaque PV réservé à sa PVC | classe `nfs-client` |
| Répertoires NFS | préparés par `setup-nfs-server.sh` | un sous-répertoire `<namespace>-<pvc>` par volume |
| Bon usage | données existantes, contrôle total | nouveaux volumes sans intervention |

Dans les deux cas : NFSv4.1 (`hard`, `timeo=600`), politique `Retain` (supprimer une PVC ne supprime pas les données), export limité au réseau du cluster. `claimRef` empêche qu'un PV de taille voisine soit lié à la mauvaise PVC.

**Réseau et sécurité.** Les NetworkPolicy autorisent extérieur vers web, web vers phpfpm, phpfpm vers mariadb, et refusent le reste. Flannel ne les applique pas : elles prennent effet avec un CNI comme Calico ou Cilium. Les mots de passe viennent d'un Secret généré par Kustomize depuis `secrets.env` (ignoré par git) ; `wp-config.php` lit la base dans l'environnement.

**Images sur les nœuds.** kubelet lit les images dans containerd (espace de noms `k8s.io`), pas dans le stockage de Docker : le script de construction importe les images dans containerd ; sinon, passer par un registre.

**Labo** (`Vagrantfile`) : quatre VM Debian 12 sur un réseau privé fictif `10.20.0.0/24` : `nfs` (.40), `cp1` (.10), `worker1` (.11), `worker2` (.12).

## Stack

| Domaine | Outils |
|---|---|
| Conteneurs | Docker, Docker Compose, images Alpine 3.20 (MariaDB, PHP-FPM 8.3, Apache 2.4) |
| Orchestration | Kubernetes 1.30 (kubeadm, containerd), Flannel, Kustomize |
| Stockage | NFSv4.1 (nfs-kernel-server), PV/PVC, StorageClass, nfs-subdir-external-provisioner |
| Application | WordPress 6.6, MariaDB, PHP-FPM, Apache `mod_proxy_fcgi` |
| Labo | Vagrant, VirtualBox, Bash |

## Démarrage rapide

**Docker Compose**, sur un seul hôte :

```bash
cd docker
cp .env.example .env              # remplacer les mots de passe
docker compose up -d --build      # puis http://localhost:8080
```

**Kubernetes** (environ 11 Go de RAM pour les quatre VM) :

```bash
vagrant up nfs cp1                # serveur NFS, puis plan de contrôle et Flannel
vagrant up worker1 worker2        # les workers rejoignent le cluster
# images sur les nœuds qui exécutent les pods (ou pousser vers un registre)
for n in worker1 worker2; do
  vagrant ssh $n -c "sudo apt-get install -y docker.io && sudo /vagrant/scripts/build-images.sh"
done
# depuis cp1
cp k8s/base/secrets.env.example k8s/base/secrets.env   # remplacer les valeurs
./scripts/deploy.sh dynamic-nfs   # ou static-nfs
```

L'adresse du serveur NFS (`10.20.0.40`) est écrite dans `k8s/components/nfs-provisioner/deployment.yaml` et `k8s/overlays/static-nfs/pv-nfs.yaml` : à adapter hors du labo.

## Structure du dépôt

```
.
├── docker/                    trois images et docker-compose.yml
│   ├── mariadb/               Dockerfile, server.cnf, entrypoint d'initialisation
│   ├── php-fpm/               Dockerfile (WordPress vérifié par somme SHA-1), www.conf, entrypoint
│   └── apache/                Dockerfile, wordpress.conf (FastCGI vers PHP-FPM)
├── k8s/
│   ├── base/                  namespace, ConfigMap, Secret généré, StatefulSet, Deployments,
│   │                          Services, Ingress, NetworkPolicy, PVC des fichiers
│   ├── components/nfs-provisioner/   RBAC, Deployment et StorageClass de nfs-subdir
│   └── overlays/
│       ├── static-nfs/        PV statiques + patches de classe (approche du projet)
│       └── dynamic-nfs/       base + provisionneur (par défaut)
├── scripts/                   serveur NFS, nœuds, plan de contrôle, workers, images, déploiement
├── Vagrantfile                labo de quatre VM
└── docs/diagrams/             sources Graphviz et SVG générés
```

## État du projet

- Constats du projet d'origine : volume NFS lu et écrit par plusieurs pods à la fois, données conservées après suppression des conteneurs, performances correctes pour des fichiers légers. Aucune mesure chiffrée.
- Vérifié sur cette version : les deux overlays, assemblés hors cluster, passent objet par objet (23 pour `dynamic-nfs`, 17 pour `static-nfs`) la validation de schéma Kubernetes 1.30 en mode strict (`kubernetes-validate`) ; YAML validés par yamllint, scripts par shellcheck, Vagrantfile par `ruby -c`, Compose par `docker compose config`.
- Non vérifié : `kustomize build` et `kubectl` absents de la machine de préparation (assemblage refait par un script équivalent) ; labo de quatre VM non relancé ; images non reconstruites.
- Limite connue : serveur NFS unique (point unique de panne) et `no_root_squash`, les entrypoints initialisant les volumes en root. Acceptable sur un réseau de labo isolé ; en production, il faudrait un NAS redondé ou un stockage distribué, des conteneurs non root et `root_squash`.
- Repris du projet d'origine : les trois images et leurs entrypoints, la structure de l'application sur Kubernetes, les PV et PVC NFS statiques, les sondes, le NodePort 30080, les scripts du serveur NFS et du cluster, l'analyse du stockage (matrice de risques et arbre de décision statique ou dynamique, support de présentation de 11 pages).
- Réécrit ou ajouté : Kustomize (base, overlays, composant), StatefulSet à la place du Deployment MariaDB, variante dynamique nfs-subdir, Ingress et NetworkPolicy, Secret généré au lieu de valeurs encodées dans le dépôt, `wp-config.php` sans mot de passe en clair, verrou contre la copie concurrente de WordPress par deux pods, sondes MariaDB sans mot de passe dans la ligne de commande, configuration Apache et MariaDB dans des fichiers au lieu de suites d'`echo`, import des images dans containerd, Vagrantfile des quatre VM, NFSv4 seul.
- Retirés : l'application Java d'un exercice précédent (sans rapport avec le stockage), le tableau de bord Kubernetes installé avec un compte administrateur, les adresses du réseau d'origine.

## Mon rôle

- Projet d'origine mené à deux du début à la fin : les trois Dockerfile et le fichier Compose ; les scripts d'installation (serveur NFS, plan de contrôle kubeadm avec Flannel, jonction des workers) ; les manifests (namespace, ConfigMap, Secret, PV et PVC NFS, déploiements, services, sondes) ; l'analyse du stockage (matrice de risques : serveur NFS point unique de panne, droits UID/GID, saturation, suppression accidentelle ; arbre de décision statique ou dynamique).
- Reprise seul de l'ensemble pour ce dépôt : Kustomize, StatefulSet MariaDB, variante dynamique, Vagrantfile du labo complet, scripts réécrits, corrections (voir [État du projet](#état-du-projet)).

## Licence

Tous droits réservés (projet mené à deux, voir [LICENSE](LICENSE)). Les marques citées appartiennent à leurs propriétaires.
