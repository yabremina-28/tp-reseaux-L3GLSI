![Logo](captures/image1.png)

**COMPTE RENDU DE TRAVAUX PRATIQUES**

**Configuration et utilisation de RDP**

**Services Réseaux Avancées**

Réalisé par : Yaye Adji Aminatou Yabre & Fatima Zahra Diop

Novembre 2026

## 1. Introduction

L'accès à distance est devenu un besoin courant en administration des systèmes et des réseaux : il permet de dépanner une machine, de gérer un serveur ou de travailler sur un poste situé ailleurs, sans être physiquement devant. Le protocole RDP (Remote Desktop Protocol), développé par Microsoft, répond à ce besoin. Il fonctionne sur le port TCP 3389, transmet l'affichage, le clavier et la souris de la machine distante, et chiffre les échanges entre le client et le serveur.

Ce TP a pour objectif de configurer et d'utiliser RDP pour accéder à un ordinateur Windows à distance de manière sécurisé

## 2. Partie 1 : Activer le Bureau à distance sur le serveur Windows

**Étape 1. Vérifier la version de Windows.**

Dans Paramètres \> Système \> Informations système, on a comme edition Windows 11 pro.

![Capture 2](captures/image2.png)

**Étape 2. Activer le Bureau à distance.**

Dans Paramètres \> Système \> Bureau à distance, on active l'option, puis noter le nom du PC **AminaaaYabre** et l'adresse IP **192.168.1.6** à utiliser pour la connexion.

![Capture 3](captures/image3.png)

**Étape 3. Autoriser des utilisateurs.**

Par défaut, seuls les administrateurs peuvent se connecter. Pour en ajouter d'autres : Sélectionner les utilisateurs pouvant utiliser le Bureau à distance \> Ajouter \> saisir le nom \> OK.

![Capture 4](captures/image4.png)

**Étape 4. Vérifier le pare-feu.**

Dans le Pare-feu Windows Defender, les règles Bureau à distance (TCP-In) et Bureau à distance (UDP-In) doivent être activées.

![Capture 5](captures/image5.png)

## 4. Partie 2 : connexion depuis un client Windows

**Étape 1. Ouvrir l'outil.**

Sur le client, lancer « Connexion Bureau à distance » (recherche « Remote Desktop », ou commande mstsc).

![Capture 6](captures/image6.png)

**Étape 2. Saisir les informations.**

Entrer l'adresse IP ou le nom du serveur dans le champ Ordinateur, cliquer sur Se connecter, puis saisir le nom d'utilisateur et le mot de passe d'un compte autorisé.

![Capture 7](captures/image7.png)

## 5. Partie 3 : connexion depuis un client Linux (Remmina)

**Étape 1. Installer Remmina**:

![Capture 8](captures/image8.png)

**Étape 2. Configurer la connexion**

Dans Remmina, on clique sur Nouvelle connexion, choisir le protocole RDP, saisir l'adresse IP ou le nom du serveur, puis le nom d'utilisateur et le mot de passe, et cliquer sur Enregistrer et se connecter.

![Capture 9](captures/image9.png)

**Étape 3. Tester la connexion.**

On teste la connexion:

![Capture 10](captures/image10.png)

## 6. Partie 4 : RDP sous VirtualBox

VirtualBox peut exposer une machine virtuelle via RDP. On active le serveur dans les réglages de la VM, puis on se connecte à l'adresse IP de la machine physique (l'hôte).

**Étape 1. Activer le serveur RDP de la VM.**

Dans Configuration \> Affichage \> Écran distant : On coche Activer le serveur, port 3389, puis valider et démarrer la machine.

![Capture 11](captures/image11.png)

**Étape 2. Relever l'adresse IP de l'hôte**

On a utilise tailscale

![Capture 12](captures/image12.jpeg)

**Étape 3. Se connecter depuis un client Windows.**

Dans Connexion Bureau à distance, saisir l'adresse IP de l'hôte.

![Capture 13](captures/image13.jpeg)

**Étape 4. Manipuler la VM.**

Une fois la session ouverte, on exécute une commande dans la VM (par exemple ip a) pour prouver que le contrôle à distance fonctionne.

![Capture 14](captures/image14.jpeg)

![Capture 15](captures/image15.jpeg)

**Conclusion**

Ce TP nous a permis de configurer et d'utiliser le protocole RDP (Remote Desktop Protocol, port TCP 3389) pour accéder à distance à une machine. Nous avons activé le Bureau à distance sur un serveur Windows Pro, autorisé les utilisateurs, vérifié les règles du pare-feu, puis établi des connexions depuis un client Windows (mstsc) et depuis un client Linux (Remmina sous Kali). Nous avons aussi exposé l'écran d'une machine virtuelle via le serveur RDP de VirtualBox, et prouvé le contrôle à distance en exécutant la commande ip a dans la VM.
