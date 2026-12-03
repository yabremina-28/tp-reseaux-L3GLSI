![Logo](captures/image1.png)

**COMPTE RENDU DE TRAVAUX PRATIQUES**

**SSh**

**Services Reseaux Avances**

Réalisé par : Yaye Adji Aminatou Yabre & Fatima Zahra Diop

L3-GLSI_C

Novembre 2026

## Introcduction

Ce TP montre comment sécuriser l'accès à une machine distante avec SSH : installation du serveur, connexion par mot de passe, authentification par clés, puis tunnel SSH pour faire passer HTTP par le port 22. On a utilisee deux machines Kali linux comme server et windows.

## Étape 1 : installation du serveur SSH

Sur la machine serveur (Linux), on installe OpenSSH, on l'active au démarrage et on le lance.

![Capture 2](captures/image2.png)

![Capture 3](captures/image3.png)

On vérifie ensuite que le port 22 est en écoute :

![Capture 4](captures/image4.png)

## Étape 2 : connexion SSH depuis le client Windows

On relève d'abord l'adresse IP du serveur.

```bash
ip a
```

![Capture 5](captures/image5.png)

Depuis le client Windows, on se connecte avec un compte existant sur le serveur.

![Capture 6](captures/image6.png)

## Étape 3 : authentification par clés SSH

### 3.1 Générer la paire de clés sur le serveur

Une paire de clés RSA est générée sur sur le serveur :

![Capture 7](captures/image7.png)

### 3.2 Vérifier la présence des fichiers

Les fichiers id_rsa (clé privée) et id_rsa.pub (clé publique) sont présents dans ~/.ssh.

![Capture 8](captures/image8.png)

### 3.3 Autoriser la clé sur le client

Sur le client Linux, la clé reçue doit être ajoutée au fichier des clés autorisées, sinon un mot de passe sera encore demandé.

![Capture 9](captures/image9.png)

### 3.4 Test de connexion sans mot de passe

```bash
ssh chinatsu@192.168.1.168
```

![Capture 10](captures/image10.png)

## Étape 4 : tunnel SSH

**Principe :** le tunnel fait passer un autre protocole (HTTP, MySQL, FTP) à l'intérieur de la connexion SSH chiffrée, donc par le seul port 22 ouvert sur le serveur. Le compte Amina doit exister sur le serveur.

### 4.1 Préparer les services sur le serveur

Le serveur web Apache est installé sur Kali. Son état est active (running).

![Capture 11](captures/image11.png)

### 4.2 Tunnel vers le serveur web

Le tunnel est créé depuis Windows avec ssh -L 1024:127.0.0.1:80 chinatsu@192.168.1.7. Le port local 1024 est redirigé vers le port 80 de Kali.

![Capture 12](captures/image12.png)

Dans le navigateur, http://localhost:1024 affiche la page par défaut d'Apache de Kali. Le trafic HTTP passe par le tunnel chiffré, donc seul le port 22 est utilisé.

![Capture 13](captures/image13.png)

## Conclusion

Ce TP a permis d'installer un serveur SSH et de s'y connecter par mot de passe, puis par clés, ce qui évite de saisir un mot de passe et renforce la sécurité. Il a aussi montré qu'un tunnel SSH permet de faire passer un autre protocole (HTTP, base de données) par le seul port 22, de façon chiffrée. Ces techniques sécurisent l'administration et l'accès aux services d'une machine distante.
