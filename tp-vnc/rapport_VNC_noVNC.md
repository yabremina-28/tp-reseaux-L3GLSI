![Page de garde](images/image1.png)

**COMPTE RENDU DE TRAVAUX PRATIQUES**

**VNC_noVNC**

**Services Réseaux Avancées**

Réalisé par : Yaye Adji Aminatou Yabre & Fatima Zahra Diop

Novembre 2026

# Introduction

Le contrôle à distance d’une machine est une opération courante en administration système. VNC (Virtual Network Computing) permet d’afficher et de piloter le bureau d’une machine distante, tandis que noVNC rend cet accès possible directement depuis un navigateur web, sans installer de logiciel client.

Ce TP a pour objectif de configurer un serveur VNC sur une machine Linux, de s’y connecter depuis une machine cliente, de sécuriser la connexion par un tunnel SSH, puis de mettre en place noVNC pour un accès via navigateur.

# Partie 1 : Installation et configuration du serveur VNC

## 1.1 Mise à jour du système

Avant toute installation, les paquets de la machine serveur sont mis à jour afin de partir d’un système à jour.

> **sudo apt update && sudo apt upgrade -y**

![Capture 1](images/image2.png)

## 1.2 Installation de TigerVNC et de l’environnement XFCE

TigerVNC est le serveur VNC utilisé. XFCE, un environnement de bureau léger, est installé pour fournir l’interface graphique distante.

> **sudo apt install tigervnc-standalone-server -y**
>
> **sudo apt install xfce4 xfce4-goodies -y**

![Capture 2](images/image3.png)

## 1.3 Initialisation du serveur et définition du mot de passe

La commande suivante crée la configuration initiale et demande un mot de passe de connexion. Le display :1 correspond au port TCP 5901.

> **vncserver :1**

![Capture 3](images/image4.png)

## 1.4 Arrêt du serveur et configuration du fichier xstartup

Le serveur est arrêté pour modifier le script de démarrage ~/.vnc/xstartup, qui indique à VNC de lancer XFCE.

![Capture 4](images/image5.png)

Le script est ensuite rendu exécutable, puis le serveur est relancé pour appliquer la configuration.

> **chmod +x ~/.vnc/xstartup**
>
> **vncserver :1**

![Capture 5](images/image6.png)

# Partie 2 : Connexion depuis une machine cliente

## 2.1 Configuration du client RealVNC Viewer

Sur la machine cliente, RealVNC Viewer est installé. Une nouvelle connexion est créée avec l’adresse du serveur suivie du numéro de display.

> **100.x.y.z:1**

![Capture 6](images/image7.png)

## 2.2 Test de la connexion

Après saisie du mot de passe VNC, le bureau XFCE du serveur s’affiche sur le client. Le fonctionnement est vérifié en ouvrant un terminal et en lançant quelques commandes.

![Capture 7](images/image8.png)

# Partie 3 : Sécurisation de la connexion par tunnel SSH

## 3.1 Création du tunnel SSH

Par défaut, le trafic VNC n’est pas chiffré. Un tunnel SSH est donc créé depuis le client pour rediriger le port local 5901 vers le port 5901 du serveur, en chiffrant les échanges.

> **ssh -L 5901:localhost:5901 utilisateur@100.x.y.z**

![Capture 8](images/image9.png)

## 3.2 Connexion VNC à travers le tunnel

Le client VNC se connecte désormais à localhost:5901. Tailscale chiffre déjà le trafic entre les deux machines ; le tunnel SSH demandé par le TP ajoute une seconde couche de protection. L’avertissement « Unencrypted connection » concerne uniquement la couche VNC : le trafic est bien chiffré par SSH entre le client et le serveur.

![Capture 9](images/image10.png)

## 3.3 Vérification du chiffrement

Les journaux d’authentification du serveur confirment que la connexion est arrivée par SSH, avec l’ouverture d’une session pour l’utilisateur concerné.

> sudo journalctl -u ssh -n 20 --no-pager

![Capture 10](images/image11.png)

# Partie 4 : Mise en place de noVNC

## 4.1 Installation de noVNC

Le dépôt noVNC est cloné depuis GitHub dans le répertoire /opt.

> **sudo apt install git -y**
>
> **cd /opt**
>
> **sudo git clone https://github.com/novnc/noVNC.git**
>
> **cd /opt/noVNC**

![Capture 11](images/image12.png)

![Capture 12](images/image13.png)

## 4.2 Installation de Websockify

Websockify assure la conversion entre les WebSockets du navigateur et le rotocole TCP de VNC. Il est installé avec pip.

![Capture 13](images/image14.png)

## 4.3 Configuration de la session VNC

Une session VNC est lancée sur le display :1, puis le fichier xstartup est vérifié et rendu exécutable. La session est ensuite redémarrée.

## 4.4 Lancement du proxy noVNC

Le script novnc_proxy fait le lien entre le serveur VNC (localhost:5901) et le navigateur. Il écoute sur le port 6080.

![Capture 14](images/image15.png)

## 4.5 Accès via le navigateur

L’interface noVNC est accessible à l’adresse suivante, où ip_du_serveur est l’adresse du serveur :

> **http://ip_du_serveur:6080/vnc.html**

![Capture 15](images/image16.jpeg)

## 4.6 Sécurisation par tunnel SSH (optionnel)

Comme pour VNC, un tunnel SSH chiffre les échanges entre le navigateur et le serveur. L’accès se fait ensuite via localhost.

> **http://localhost:6080/vnc.html**

![Capture 16](images/image17.png)

![Capture 17](images/image18.png)

## 4.7 Tests et vérification

Après clic sur « Connecter » et saisie du mot de passe, le bureau du serveur s’affiche dans le navigateur. Un terminal est ouvert pour confirmer que la session est pleinement fonctionnelle.

Pour tester la stabilité du service, la machine est redémarrée afin de vérifier si VNC et noVNC se relancent automatiquement.

![Capture 18](images/image19.png)

![Capture 19](images/image20.png)

# Conclusion

Ce TP a permis de mettre en place un serveur VNC avec TigerVNC et XFCE, de s’y connecter avec RealVNC Viewer, puis de sécuriser les échanges grâce à un tunnel SSH. La mise en œuvre de noVNC a ensuite montré qu’il est possible de contrôler une machine à distance depuis un simple navigateur.

Le tunnel SSH reste indispensable pour protéger les données, car VNC et noVNC, sans chiffrement supplémentaire, transmettent le trafic en clair. Cette solution est pratique et multiplateforme pour l’administration à distance sous Linux.
