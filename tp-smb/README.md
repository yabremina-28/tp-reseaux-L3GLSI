# TP SMB/Samba : PME SMARTTECH (domaine `glsi.lan`)

Partage de fichiers sécurisé entre Windows et Linux, intégré à Kea (DHCP), bind9 (DNS), SSH, RDP et noVNC. Le détail, les captures et le rapport de tests sont dans [RAPPORT.md](RAPPORT.md).

Binôme : Yaye Adji Aminatou YABRE et Fatima Zahra DIOP (ESP/UCAD, L3 GLSI).

## Machines

| Machine | Rôle | Adresse |
|---|---|---|
| `srv` (VM) | Kea, bind9, Samba, SSH, xrdp, noVNC | 192.168.56.10 |
| `cli-linux` (VM) | client Linux, lance les tests | 192.168.56.50 (réservation Kea) |
| `pc-win` (PC Windows) | partage `Direction` | 192.168.56.1 |

Réseau : réseau privé hôte VirtualBox `192.168.56.0/24`. Aucun mot de passe n'est dans le dépôt (le mot de passe Kea est `XXXX`).

## Contenu

```
conf/      configurations versionnées (kea, dns, ssh, samba, services, fstab)
spec/      matrice-droits.yaml : qui accède à quoi
scripts/   appliquer-matrice.py (srv), windows/*.ps1 (PC Windows)
tests/     lancer-tests.sh (cli-linux)
captures/  preuve-chiffrement.txt
docs/img/  captures du rapport
```

## Utilisation

**1. Sur `srv` : appliquer la matrice des droits** (idempotent, à relancer après toute modification du YAML)

```
sudo python3 tp-smb/scripts/appliquer-matrice.py
```

Le script crée les groupes, les utilisateurs, les comptes Samba, les dossiers et `/etc/samba/smb.conf`. Les mots de passe Samba sont demandés au clavier la première fois.

**2. Sur le PC Windows (PowerShell en administrateur) : partage `Direction` et règle NRPT**

```
.\tp-smb\scripts\windows\partage-direction.ps1
.\tp-smb\scripts\windows\nrpt-ajouter.ps1
```

**3. Sur `cli-linux` : lancer les tests** (une seule commande)

```
bash ~/tp-smb/tests/lancer-tests.sh
```

Les tests utilisent une copie de `spec/matrice-droits.yaml` placée dans `~/tp-smb/spec/` et lisent les mots de passe dans `~/.smarttech-tests.secret` (format `utilisateur:motdepasse`, hors dépôt). Le résultat attendu est `37 reussis, 0 echecs, 0 ignores`.

**Ajouter un utilisateur** : l'ajouter dans `spec/matrice-droits.yaml`, relancer `appliquer-matrice.py` sur `srv`, copier le YAML sur `cli-linux`, puis relancer les tests.

## Fin du TP

Remettre le PC Windows en état, **après la démonstration seulement** :

```
.\tp-smb\scripts\windows\remise-en-etat.ps1
```
