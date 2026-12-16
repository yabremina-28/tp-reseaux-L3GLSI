# Rapport de TP : partage de fichiers SMB/Samba pour la PME SMARTTECH (domaine `glsi.lan`)

| | |
|---|---|
| **Établissement** | École Supérieure Polytechnique (ESP/UCAD), Dakar |
| **Filière** | L3 GLSI |
| **Binôme** | Yaye Adji Aminatou YABRE et Fatima Zahra DIOP |
| **Module** | Services Réseaux Avancés |
| **Enseignant** | Keba GUEYE |
| **Date** | 16 décembre 2026 |

> Aucun mot de passe ne figure dans ce dépôt, dans les captures ni dans ce rapport. Le mot de passe de la base Kea est remplacé par `XXXX` dans `conf/kea/kea-dhcp4.conf`. Les mots de passe des comptes Samba et des tests sont dans des fichiers locaux hors du dépôt.

## Sommaire

1. Objectif et périmètre
2. Schéma de l'architecture
3. Plan d'adressage
4. Services d'infrastructure (Kea, DNS, SSH, RDP/noVNC, NRPT)
5. Partage Windows vers Linux : `Direction` sur PC-WIN
6. Partage Linux vers Windows : Samba sur `srv`
7. Matrice des droits
8. Choix de sécurité
9. Automatisation
10. Rapport de tests
11. Preuve du chiffrement
12. Difficultés rencontrées
13. Remise en état et conclusion

---

## 1. Objectif et périmètre

La PME SMARTTECH a besoin d'un partage de fichiers sécurisé entre Windows et Linux. Nous avons ajouté un service SMB aux services déjà en place (DHCP Kea, DNS bind9, SSH, RDP et noVNC). Il y a deux sens de partage :

- **Windows vers Linux** : le PC Windows (`pc-win`) partage un dossier `Direction`, monté de façon permanente sur `cli-linux` par son nom `pc-win.glsi.lan`.
- **Linux vers Windows** : le serveur `srv` expose avec Samba les partages `projets`, `direction` et `homes`, selon une matrice de droits décrite dans un fichier YAML.

Les exigences de sécurité sont : SMB3 minimum, signature obligatoire, chiffrement exigé sur `direction`, aucun accès invité, Samba limité au réseau privé hôte. Un script de tests lancé depuis `cli-linux` vérifie l'ensemble.

## 2. Schéma de l'architecture

Trois machines sont reliées par un réseau privé hôte VirtualBox (`192.168.56.0/24`). `srv` possède une seconde carte (NAT) utilisée uniquement pour installer des paquets.

```mermaid
flowchart LR
  INT(("Internet<br/>paquets seulement"))
  subgraph LAN["Réseau privé hôte VirtualBox : 192.168.56.0/24, domaine glsi.lan"]
    SRV["<b>srv</b> (VM Askee)<br/>192.168.56.10<br/>Kea DHCP + MariaDB, bind9<br/>Samba, OpenSSH, xrdp, noVNC"]
    CLI["<b>cli-linux</b> (VM client1)<br/>192.168.56.50<br/>réservation Kea"]
    WIN["<b>pc-win</b> (PC Windows)<br/>192.168.56.1<br/>partage Direction, NRPT"]
  end
  INT -. "enp0s3 NAT 10.0.2.15" .- SRV
  CLI -- "DHCP, DNS, SSH par clé, SMB3" --> SRV
  CLI -- "montage CIFS SMB3<br/>//pc-win.glsi.lan/Direction" --> WIN
  WIN -- "SMB3, RDP, noVNC, SSH<br/>via fichiers / bureau" --> SRV
```

Les alias DNS `fichiers.glsi.lan` et `bureau.glsi.lan` pointent vers `srv`.

## 3. Plan d'adressage

| Machine | Rôle | Interface | Adresse | Remarque |
|---|---|---|---|---|
| `srv` (VM Askee) | DHCP, DNS, Samba, SSH, RDP, noVNC | `enp0s8` (privé hôte) | 192.168.56.10/24 | Kea n'écoute que sur cette carte |
| `srv` | accès Internet pour les paquets | `enp0s3` (NAT) | 10.0.2.15/24 | Kea n'y écoute jamais |
| `cli-linux` (VM client1) | client Linux | `enp0s8` | 192.168.56.50/24 | réservation Kea par adresse MAC |
| `pc-win` | PC Windows, partage Direction | Ethernet 2 | 192.168.56.1/24 | hôte VirtualBox |

Autres paramètres du réseau :

- Plage DHCP dynamique : `192.168.56.100` à `192.168.56.200`, durée de bail 3600 s.
- Option DHCP : DNS `192.168.56.10` et domaine `glsi.lan`.
- Réservation : adresse MAC `08:00:27:03:72:7b` de `cli-linux` vers `192.168.56.50`.

![Adaptateur 2 de la VM srv en Réseau privé hôte](docs/img/virtualbox-adaptateur2-srv.jpg)

*Figure 1. Adaptateur 2 de `srv` : réseau privé hôte (et non réseau interne).*

![Adresse de pc-win](docs/img/ipconfig-windows.png)

*Figure 2. `ipconfig` sur `pc-win` : Ethernet 2 en 192.168.56.1/24.*

![Ping de Windows vers srv](docs/img/ping-win-srv.jpg)

*Figure 3. Ping de `pc-win` vers `srv` (0 % de perte).*

## 4. Services d'infrastructure

### 4.1 DHCP : Kea avec base MariaDB

Kea (`kea-dhcp4`) enregistre ses baux dans MariaDB. Extrait de la configuration (`conf/kea/kea-dhcp4.conf`, mot de passe masqué) :

```json
"interfaces-config": { "interfaces": [ "enp0s8" ] },
"lease-database": { "type": "mysql", "name": "kea", "user": "kea",
                    "password": "XXXX", "host": "localhost" },
"subnet4": [ {
  "subnet": "192.168.56.0/24",
  "pools": [ { "pool": "192.168.56.100 - 192.168.56.200" } ],
  "option-data": [
    { "name": "domain-name-servers", "data": "192.168.56.10" },
    { "name": "domain-name", "data": "glsi.lan" } ],
  "reservations": [ { "hw-address": "08:00:27:03:72:7b",
                      "ip-address": "192.168.56.50", "hostname": "cli-linux" } ]
} ]
```

Kea n'écoute que sur `enp0s8` (réseau privé hôte). Au démarrage de la machine, Kea tombait en échec parce que MariaDB n'était pas encore prête. Nous avons ajouté un fichier de surcharge systemd (`After=mariadb.service`, `Wants=mariadb.service`, `Restart=on-failure`, `RestartSec=5`).

![Surcharge systemd de Kea](docs/img/kea-override-systemd.jpg)

*Figure 4. Surcharge systemd : Kea attend MariaDB et redémarre en cas d'échec.*

![cli-linux reçoit 192.168.56.50, le DNS et le domaine](docs/img/cli-kea-ip-resolv.png)

*Figure 5. `cli-linux` reçoit 192.168.56.50, `search glsi.lan` et `nameserver 192.168.56.10` par Kea.*

Après un redémarrage, les sept services (`mariadb`, `kea-dhcp4-server`, `named`, `smbd`, `xrdp`, `vncserver`, `novnc`) sont `active`. La même capture montre que le dépôt contient `"password": "XXXX"`, et les adresses de `srv`.

![Services actifs, mot de passe masqué, adresses de srv](docs/img/srv-services-ip.png)

*Figure 6. Sept services actifs, mot de passe Kea masqué dans le dépôt, adresses de `srv`.*

### 4.2 DNS : bind9

`bind9` sert deux zones : `glsi.lan` (directe) et `56.168.192.in-addr.arpa` (inverse). Le numéro de série de la zone est incrémenté à chaque modification.

| Nom | Type | Valeur |
|---|---|---|
| `srv.glsi.lan` | A | 192.168.56.10 |
| `pc-win.glsi.lan` | A | 192.168.56.1 |
| `cli-linux.glsi.lan` | A | 192.168.56.50 |
| `fichiers.glsi.lan` | CNAME | `srv.glsi.lan` |
| `bureau.glsi.lan` | CNAME | `srv.glsi.lan` |
| 10, 1, 50 (zone inverse) | PTR | `srv`, `pc-win`, `cli-linux` |

Le serveur n'écoute que sur `127.0.0.1` et `192.168.56.10`, répond au réseau `192.168.56.0/24` et transmet les autres requêtes à `8.8.8.8` et `1.1.1.1`.

![Résolution directe](docs/img/dig-direct.png)

*Figure 7. `dig +short` des cinq noms (les alias renvoient `srv.glsi.lan.` puis l'adresse).*

![Résolution inverse](docs/img/dig-inverse.png)

*Figure 8. Résolution inverse des trois adresses.*

### 4.3 SSH par clé uniquement

La configuration est dans `/etc/ssh/sshd_config.d/10-smarttech.conf` : authentification par clé activée, mot de passe désactivé, `KbdInteractiveAuthentication no`, connexion root interdite. Chaque client génère une clé ed25519 et la copie sur `srv`.

![Configuration sshd](docs/img/sshd-config.png)

*Figure 9. Fichier `10-smarttech.conf`, validé par `sshd -t` avant le redémarrage.*

![Connexion par clé depuis cli-linux](docs/img/ssh-cle-cli.png)

*Figure 10. Depuis `cli-linux` : génération de la clé, copie sur `srv`, puis `hostname` renvoie `Askee`.*

![Connexion par clé depuis Windows](docs/img/ssh-cle-windows.png)

*Figure 11. Depuis Windows : même procédure.*

![Mot de passe refusé](docs/img/ssh-mdp-refuse.png)

*Figure 12. Sans clé, la connexion est refusée : `Permission denied (publickey)`.*

### 4.4 RDP, noVNC et règle NRPT

- `xrdp` (session Xfce) répond sur le port 3389. `TightVNC` écoute uniquement en local (`127.0.0.1:5901`) et `noVNC` (`websockify`) le publie sur `192.168.56.10:6080`. Les deux services sont gérés par systemd (`vncserver.service` et `novnc.service`).
- Sur Windows, la règle NRPT (`Add-DnsClientNrptRule`) envoie les requêtes du suffixe `.glsi.lan` vers `192.168.56.10`. Ainsi `bureau.glsi.lan` se résout depuis Windows.

![Règle NRPT](docs/img/nrpt-regle.png)

*Figure 13. Règle NRPT : espace de noms `.glsi.lan`, serveur DNS 192.168.56.10.*

![RDP vers bureau.glsi.lan](docs/img/rdp-bureau.jpg)

*Figure 14. Connexion Bureau à distance vers `bureau.glsi.lan`.*

![noVNC par bureau.glsi.lan](docs/img/novnc-bureau.jpg)

*Figure 15. noVNC dans le navigateur : `bureau.glsi.lan:6080/vnc.html`.*

## 5. Partage Windows vers Linux : `Direction` sur PC-WIN

Le script `scripts/windows/partage-direction.ps1` crée :

- le groupe local `direction` et l'utilisateur `dg` (mot de passe saisi au clavier, jamais écrit dans un fichier) ;
- le dossier `C:\Direction`, avec des droits NTFS posés par `icacls` : Administrateurs et SYSTEM en contrôle total, groupe `direction` en modification ;
- le partage SMB `Direction`, accessible en contrôle total uniquement au groupe `direction` ;
- la désactivation de SMBv1 ;
- une règle de pare-feu « TP SMARTTECH SMB » (port 445, depuis `192.168.56.0/24` uniquement).

![Droits du partage et SMBv1 désactivé](docs/img/windows-partage.png)

*Figure 16. Seul le groupe `direction` a accès au partage ; `EnableSMB1Protocol` vaut `False`.*

![Droits NTFS et contenu de C:\Direction](docs/img/windows-icacls-dir.png)

*Figure 17. Droits NTFS du dossier et fichier `test-montage.txt` écrit depuis `cli-linux`.*

Sur `cli-linux`, le dossier est monté de façon permanente par son nom, avec des identifiants protégés. Ligne de `/etc/fstab` (versionnée dans `conf/fstab-direction.txt`) :

```
//pc-win.glsi.lan/Direction /mnt/direction cifs credentials=/etc/smb-creds-direction,vers=3.0,uid=1000,gid=1000,_netdev,nofail,x-systemd.automount 0 0
```

- `credentials=` pointe vers un fichier lisible seulement par root (droits 600), hors du dépôt.
- `vers=3.0` impose SMB3.
- `_netdev,nofail,x-systemd.automount` évitent de bloquer le démarrage si le PC Windows est éteint.

![Montage sur cli-linux](docs/img/cli-montage.png)

*Figure 18. Montage `//pc-win.glsi.lan/Direction` sur `/mnt/direction` et ligne fstab correspondante.*

![Droits du fichier d'identifiants](docs/img/cli-creds-droits.png)

*Figure 19. Le fichier d'identifiants est en `-rw-------`, propriétaire root (son contenu n'est pas affiché).*

## 6. Partage Linux vers Windows : Samba sur `srv`

La configuration `/etc/samba/smb.conf` est **générée** par le script `scripts/appliquer-matrice.py` à partir de la matrice des droits. Elle contient, dans la section `[global]` :

| Paramètre | Rôle |
|---|---|
| `server min protocol = SMB3` | refuse SMB1 et SMB2 |
| `server signing = mandatory` | signature obligatoire |
| `map to guest = Never`, `restrict anonymous = 2` | aucun accès invité ni anonyme |
| `interfaces = lo 192.168.56.10/24`, `bind interfaces only = yes`, `hosts allow = 127.0.0.1 192.168.56.0/24` | Samba limité au réseau privé hôte |
| `netbios aliases = fichiers bureau` | noms de service `fichiers` et `bureau` |

Seul le partage `[direction]` ajoute `smb encrypt = required`.

![testparm et ports d'écoute de smbd](docs/img/srv-testparm-ss.png)

*Figure 20. `testparm` : SMB3 minimum, signature requise, chiffrement requis seulement sur `direction`. `ss` : `smbd` n'écoute que sur 127.0.0.1, 192.168.56.10 et ::1.*

## 7. Matrice des droits

Le fichier `spec/matrice-droits.yaml` est la source unique de vérité : le script d'application et le script de tests en dépendent.

| Utilisateur | Groupes | `projets` | `direction` (chiffré) | `homes` |
|---|---|---|---|---|
| `bouki` | `glsi` | lecture + écriture | aucun accès | son dossier uniquement |
| `toto` | `glsi` | lecture + écriture | aucun accès | son dossier uniquement |
| `dg` | `glsi`, `direction` | lecture + écriture | lecture + écriture | son dossier uniquement |

![Fichier matrice-droits.yaml](docs/img/matrice-yaml.jpg)

*Figure 21. Contenu de `spec/matrice-droits.yaml`.*

## 8. Choix de sécurité

| Exigence | Mise en œuvre | Preuve |
|---|---|---|
| SMB3 minimum | `server min protocol = SMB3` (Samba) ; `vers=3.0` (montage) ; SMBv1 désactivé sur Windows | Figures 16, 18, 20 |
| Signature obligatoire | `server signing = mandatory` | Figure 20 |
| Chiffrement sur `direction` | `smb encrypt = required` dans `[direction]` seulement | Figure 20 et section 11 |
| Pas d'accès invité | `map to guest = Never`, `restrict anonymous = 2` | Tests « invité refusé » |
| Samba limité au réseau privé hôte | `bind interfaces only`, `interfaces`, `hosts allow` | Figure 20 |
| SSH par clé uniquement | `PasswordAuthentication no` | Figures 9 à 12 |
| Aucun mot de passe dans le dépôt | mot de passe Kea masqué (`XXXX`), mots de passe saisis ou stockés hors dépôt (`/etc/smarttech/`, `~/.smarttech-tests.secret`) | Figure 6 |
| Kea jamais sur la carte en pont | `interfaces: ["enp0s8"]` | Section 4.1 |

## 9. Automatisation

- **`scripts/appliquer-matrice.py`** (à lancer avec `sudo` sur `srv`) : lit le YAML puis crée les groupes, les utilisateurs système (sans shell de connexion), les comptes Samba, les dossiers (propriétaire root, groupe, droits `2770`), et écrit `/etc/samba/smb.conf`. Il sauvegarde l'ancien fichier, valide le nouveau avec `testparm` et le restaure en cas d'erreur. Il est **idempotent** : un deuxième passage affiche « déjà présent » et ne redemande aucun mot de passe.
- **`scripts/windows/partage-direction.ps1`**, **`nrpt-ajouter.ps1`** : partage `Direction` côté Windows et règle NRPT.
- **`scripts/windows/remise-en-etat.ps1`** : supprime le partage, la règle de pare-feu, l'utilisateur `dg`, le groupe `direction` et la règle NRPT. Il est exécuté à la fin du TP, après la démonstration.
- **`tests/lancer-tests.sh`** : tests automatisés lancés depuis `cli-linux` (section 10).

## 10. Rapport de tests

Une seule commande, lancée depuis `cli-linux`, exécute les tests :

```
bash ~/tp-smb/tests/lancer-tests.sh
```

Les lignes de la matrice sont **générées à partir du YAML** : ajouter un utilisateur dans le YAML ajoute ses tests. Les mots de passe sont lus dans un fichier local hors dépôt.

| Section | Tests | Nombre |
|---|---|---|
| DHCP (Kea) | adresse 192.168.56.50 sur `enp0s8` ; serveur DHCP = `srv` ; DNS reçu = 192.168.56.10 ; domaine reçu = `glsi.lan` | 4 |
| DNS | `srv`, `pc-win`, `cli-linux` ; alias `fichiers` et `bureau` ; trois résolutions inverses | 8 |
| SSH | connexion par clé vers `srv` ; mot de passe SSH refusé | 2 |
| Ports ouverts | `srv` : 22, 53, 445, 3389, 6080 ; `pc-win` : 445 ; montage de `Direction` | 7 |
| Matrice des droits | 9 lignes (3 utilisateurs × 3 partages) | 9 |
| Accès invité | invité refusé sur `projets`, `direction`, `homes` | 3 |
| Chiffrement | `projets` et `homes` sans chiffrement imposé ; `direction` exigé dans `smb.conf` ; session chiffrée acceptée pour `dg` | 4 |
| **Total** | | **37** |

![Résultat des tests : 37 réussis, 0 échec](docs/img/tests-37.png)

*Figure 22. Résultat final : 37 tests réussis, 0 échec, 0 ignoré.*

**Le test détecte les pannes.** Nous avons arrêté `xrdp` sur `srv` (`sudo systemctl stop xrdp`) et relancé les tests : le script signale l'échec, puis, une fois `xrdp` redémarré, on retrouve 37 réussis.

![Échec détecté quand xrdp est arrêté](docs/img/tests-echec-xrdp.jpg)

*Figure 23. Avec `xrdp` arrêté : `[FAIL] srv : port 3389 ouvert`, soit 36 réussis et 1 échec.*

## 11. Preuve du chiffrement

Nous avons écrit un fichier contenant le texte `CONFIDENTIEL-SMARTTECH-12345` sur le partage `direction`, avec `tcpdump` en écoute sur le port 445 de `enp0s8`, puis cherché ce texte dans la capture. Les fichiers `.pcap` ne sont pas dans le dépôt.

| Cas | Occurrences du texte en clair dans la capture |
|---|---|
| Sans chiffrement | **1** |
| Avec `smb encrypt = required` | **0** |

Avec le chiffrement imposé, le contenu n'apparaît plus dans le trafic réseau. Le résultat est conservé dans `captures/preuve-chiffrement.txt`.

![Écriture sur direction par dg](docs/img/smbclient-direction-dg.jpg)

*Figure 24. Écriture de `secret-apres.txt` sur `direction` par `dg` (partage chiffré) et liste du dossier.*

## 12. Difficultés rencontrées

- **Serveur DHCP inattendu** : le client recevait `192.168.56.101` parce que VirtualBox avait son propre serveur DHCP sur le réseau privé hôte. Nous l'avons repéré avec `tcpdump` (réponse venant de `192.168.56.100`) puis supprimé avec `VBoxManage dhcpserver remove`. Le client reçoit alors `192.168.56.50` de Kea.
- **Mauvais type de réseau** : l'adaptateur de `srv` était en « Réseau interne » au lieu de « Réseau privé hôte » ; Windows ne pouvait pas joindre `srv`.
- **Kea en échec au démarrage** : MariaDB n'était pas prête, d'où la surcharge systemd (section 4.1).
- **Samba et les noms** : Samba refusait `fichiers.glsi.lan` (« Hostname is not ours »). `srv` utilisait le DNS de la box et ne connaissait pas ces noms. Nous les avons ajoutés dans `/etc/hosts` de `srv` et déclaré les alias NetBIOS.
- **Sessions `xrdp` bloquées** : écran noir ou session verrouillée ; nous avons fermé les anciennes sessions avec `loginctl terminate-session`.
- **VNC** : mot de passe d'au moins 6 caractères et fichier `~/.vnc/xstartup` pour obtenir le bureau Xfce.
- **`cli-linux` sans Internet** : un accès NAT temporaire a servi à installer `cifs-utils`, puis a été désactivé.

## 13. Remise en état et conclusion

L'infrastructure répond aux exigences : DHCP, DNS, SSH par clé, accès distant, partages SMB dans les deux sens avec SMB3, signature obligatoire, chiffrement sur `direction`, aucun accès invité, le tout vérifié par 37 tests automatisés dont les lignes de matrice viennent du YAML.

Fin du TP : le script `remise-en-etat.ps1` remet le PC Windows en état (suppression du partage, de l'utilisateur `dg`, du groupe `direction`, des règles de pare-feu et NRPT).

## Annexe : contenu du dépôt (`tp-smb/`)

```
conf/        kea/, dns/, ssh/, samba/, services/, fstab-direction.txt
spec/        matrice-droits.yaml
scripts/     appliquer-matrice.py, windows/ (partage-direction.ps1, nrpt-ajouter.ps1, remise-en-etat.ps1)
tests/       lancer-tests.sh
captures/    preuve-chiffrement.txt
docs/img/    captures du rapport
```
