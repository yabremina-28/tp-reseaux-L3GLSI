<p align="center">

![Logo](captures/logo.png)

</p>

<h3 align="center">École Supérieure Polytechnique – DGI-ESP</h3>

<p align="center">Année universitaire 2026-2027</p>

---

# RAPPORT DE TRAVAUX PRATIQUES

### Services Réseaux Avancés

---

**THÈME :** **Déploiement d’un serveur DHCP Kea**
*avec stockage des baux dans une base MariaDB*

| | |
|---|---|
| **Réalisé par** | Fatima Zahra Diop et Yaye Adji Aminatou Yabre |
| **Classe** | L3 GLSI-C |
| **Encadrant** | M. Keba Gueye |
| **Date** | 4 décembre 2026 |

---

# 1. Introduction

Dans un réseau local, l’attribution manuelle des paramètres TCP/IP à chaque machine est fastidieuse et source d’erreurs. Le protocole DHCP (Dynamic Host Configuration Protocol) automatise cette tâche : un serveur distribue dynamiquement aux clients une adresse IP, un masque de sous-réseau, une passerelle et un serveur DNS, pour une durée limitée appelée bail (lease).

Ce TP a pour objet la mise en place de Kea DHCPv4, le serveur DHCP développé par l’ISC, couplé à une base de données MariaDB qui conserve la trace de chaque bail attribué.

## 1.1 Objectifs du TP

- Créer trois machines virtuelles reliées par un réseau privé (Host-only / réseau interne).

- Configurer le serveur DHCP afin qu’il fournisse les éléments TCP/IP (adresse IP, masque, passerelle, plage d’adresses, durée du bail, DNS) aux deux autres machines.

- Configurer la base de données afin qu’elle stocke l’adresse IP, l’adresse MAC et le bail de chaque client.

# 2. Rappels théoriques

## 2.1 Le processus DORA

L’obtention d’une adresse par un client DHCP suit un échange en quatre étapes, désigné par l’acronyme DORA :

| **Étape** | **Message** | **Description**                                                         |
|-----------|-------------|-------------------------------------------------------------------------|
| D         | Discover    | Le client diffuse (broadcast) une requête pour trouver un serveur DHCP. |
| O         | Offer       | Le serveur propose une adresse IP disponible, prise dans sa plage.      |
| R         | Request     | Le client demande formellement l’adresse proposée.                      |
| A         | Acknowledge | Le serveur confirme l’attribution et enregistre le bail.                |

## 2.2 Kea et MariaDB

Kea est un serveur DHCP modulaire dont la configuration est écrite au format JSON (fichier `/etc/kea/kea-dhcp4.conf`). Il peut enregistrer ses baux dans différents moteurs de stockage ; ici, la bibliothèque `libdhcp_mysql.so` permet l’utilisation de MariaDB. Les baux IPv4 sont conservés dans la table `lease4` de la base kea.

# 3. Environnement et architecture

Le TP a été réalisé sous VirtualBox avec trois machines virtuelles Ubuntu, dont les rôles sont les suivants :

| **Machine**       | **Rôle**     | **Services / interface**                           |
|-------------------|--------------|----------------------------------------------------|
| zahraa-VirtualBox | Serveur DHCP | Kea DHCPv4 + MariaDB ; interface d’écoute : enp0s8 |
| client1           | Client DHCP  | Obtient sa configuration sur l’interface enp0s3    |
| client2           | Client DHCP  | Obtient sa configuration sur l’interface enp0s3    |

Plan d’adressage défini sur le serveur :

| **Paramètre**                | **Valeur**                      |
|------------------------------|---------------------------------|
| Réseau                       | 192.168.10.0/24                 |
| Plage d’adresses distribuées | 192.168.10.100 – 192.168.10.200 |
| Passerelle (routers)         | 192.168.10.1                    |
| Serveur DNS                  | 8.8.8.8                         |
| Durée du bail                | 3600 secondes (1 heure)         |

# 4. Réalisation

## 4.1 Installation des paquets

On installe le serveur Kea DHCPv4, l’outil d’administration `kea-admin` ainsi que le serveur de base de données MariaDB avec la commande `sudo apt install -y kea-dhcp4-server kea-admin mariadb-server`.

![Installation de Kea DHCPv4 et de MariaDB](captures/fig1_installation.png)

*Figure 1 – Installation de Kea DHCPv4 et de MariaDB*

La capture indique que les trois paquets sont installés dans leur dernière version disponible (Kea 3.0.3-1 et MariaDB 11.8.6).

## 4.2 Création de la base de données et de l’utilisateur

Dans la console MariaDB, on crée la base kea et l’utilisateur KEA, auquel on accorde tous les droits sur cette base. L’option `log_bin_trust_function_creators` est activée afin d’autoriser la création des procédures et fonctions du schéma Kea. Les privilèges sont ensuite rechargés.

![Création de la base kea et de l’utilisateur KEA dans MariaDB](captures/fig2_creation_base.png)

*Figure 2 – Création de la base kea et de l’utilisateur KEA dans MariaDB*

| **Commande SQL**                                      | **Rôle**                                     |
|-------------------------------------------------------|----------------------------------------------|
| CREATE DATABASE KEA;                                  | Crée la base de données des baux             |
| CREATE USER 'KEA'@'localhost' IDENTIFIED BY 'kea123'; | Crée l’utilisateur utilisé par Kea           |
| GRANT ALL ON kea.\* TO 'KEA'@'localhost';             | Donne tous les droits sur la base kea        |
| SET GLOBAL log_bin_trust_function_creators = 1;       | Autorise la création des fonctions du schéma |
| FLUSH PRIVILEGES;                                     | Recharge les privilèges                      |

## 4.3 Vérification du schéma de la base

Après l’initialisation du schéma Kea, on se place dans la base avec `USE kea;` puis on liste son contenu avec `SHOW TABLES;`. Les tables du schéma (dhcp4_audit, dhcp4_options, dhcp4_pool, etc.) sont bien présentes : la base est prête à recevoir les baux.

![Tables présentes dans la base kea](captures/fig3_tables_kea.png)

*Figure 3 – Tables présentes dans la base kea*

## 4.4 Configuration du serveur Kea

La configuration est écrite dans le fichier `/etc/kea/kea-dhcp4.conf` à l’aide de l’éditeur nano.

![Fichier de configuration kea-dhcp4.conf](captures/fig4_configuration.png)

*Figure 4 – Fichier de configuration `/etc/kea/kea-dhcp4.conf`*

## 4.5 Démarrage et vérification du service

Le service est redémarré pour prendre en compte la configuration (`sudo systemctl restart kea-dhcp4-server`), puis son état est contrôlé avec `sudo systemctl status kea-dhcp4-server`.

![État du service kea-dhcp4-server](captures/fig5_statut_service.png)

*Figure 5 – État du service kea-dhcp4-server*

Le service est actif (running) et activé au démarrage (enabled). Le démon kea-dhcp4 s’exécute avec le fichier de configuration `/etc/kea/kea-dhcp4.conf`, ce qui confirme que la configuration a été acceptée sans erreur.

## 4.6 Test sur le client 1

Sur client1, on réactive l’interface réseau avec `sudo nmcli device connect enp0s3` afin de déclencher une demande DHCP, puis on affiche sa configuration avec `ip a show enp0s3`.

![Obtention d’une adresse DHCP par client1](captures/fig6_client1.png)

*Figure 6 – Obtention d’une adresse DHCP par client1*

client1 a reçu l’adresse **192.168.10.103/24** (adresse MAC 08:00:27:2b:ad:77). L’adresse est marquée « dynamic » et appartient bien à la plage définie sur le serveur. Le bail restant (`valid_lft`) est d’environ 3395 secondes, cohérent avec la durée de 3600 secondes configurée.

## 4.7 Vérification des baux dans la base de données

Sur le serveur, on interroge la table `lease4` pour afficher l’adresse IP (convertie avec `INET_NTOA`), l’adresse MAC (au format hexadécimal) et la date d’expiration de chaque bail.

![Contenu de la table lease4](captures/fig7_table_lease4.png)

*Figure 7 – Contenu de la table `lease4` de la base kea*

La table contient les baux attribués depuis la plage 192.168.10.100-200. On y retrouve l’adresse **192.168.10.103** associée à l’adresse MAC **0800272BAD77**, qui correspond à client1. Chaque ligne enregistre donc bien l’adresse IP, l’adresse MAC et l’expiration du bail, ce qui répond à l’objectif de stockage demandé.

## 4.8 Test sur le client 2

Sur client2, l’interface est déconnectée puis reconnectée (`sudo nmcli device disconnect enp0s3` puis `sudo nmcli device connect enp0s3`) pour relancer le processus DORA.

![Obtention d’une adresse DHCP par client2](captures/fig8_client2.png)

*Figure 8 – Obtention d’une adresse DHCP par client2*

client2 (adresse MAC 08:00:27:95:49:e2) obtient l’adresse **192.168.10.105/24**, également attribuée dynamiquement, avec un bail d’environ 3474 secondes restantes.

# 5. Récapitulatif des résultats

| **Client** | **Adresse MAC**   | **Adresse IP obtenue** | **Interface** |
|------------|-------------------|------------------------|---------------|
| client1    | 08:00:27:2b:ad:77 | 192.168.10.103/24      | enp0s3        |
| client2    | 08:00:27:95:49:e2 | 192.168.10.105/24      | enp0s3        |

Les deux clients ont reçu une adresse comprise dans la plage 192.168.10.100 – 192.168.10.200, avec un masque /24 et un bail de 3600 secondes, conformément à la configuration du serveur.

# 6. Conclusion

Ce TP a permis de mettre en œuvre un serveur DHCP Kea fonctionnel, de la création de la base de données jusqu’aux tests côté clients. Le serveur distribue correctement les paramètres TCP/IP aux machines du réseau 192.168.10.0/24, et chaque bail est enregistré dans la table `lease4` de MariaDB avec l’adresse IP, l’adresse MAC et la date d’expiration.

L’utilisation d’une base de données pour stocker les baux présente un intérêt concret : l’historique des attributions est conservé, consultable avec de simples requêtes SQL, et il survit à un redémarrage du service. Cette architecture constitue une bonne base pour des déploiements plus importants (réservations d’adresses, haute disponibilité, supervision).
