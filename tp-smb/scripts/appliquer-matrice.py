#!/usr/bin/env python3
"""Lit spec/matrice-droits.yaml et configure groupes, utilisateurs, dossiers et Samba.
Relançable : ne recrée rien de ce qui existe déjà."""
import getpass, os, shutil, subprocess, sys
import yaml

SPEC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "spec", "matrice-droits.yaml")
SMB_CONF = "/etc/samba/smb.conf"
PWD_FILE = "/etc/smarttech/passwords.secret"  # hors dépôt, lignes "user:motdepasse", droits 600

GLOBAL = """[global]
   workgroup = WORKGROUP
   server string = SMARTTECH srv
   netbios aliases = fichiers bureau
   server role = standalone server
   interfaces = lo 192.168.56.10/24
   bind interfaces only = yes
   hosts allow = 127.0.0.1 192.168.56.0/24
   hosts deny = ALL
   server min protocol = SMB3
   server signing = mandatory
   map to guest = Never
   restrict anonymous = 2
   log file = /var/log/samba/log.%m
   max log size = 1000
"""

def run(cmd, **kw):
    return subprocess.run(cmd, check=True, text=True, **kw)

def ok(cmd):
    return subprocess.run(cmd, stdout=subprocess.DEVNULL,
                          stderr=subprocess.DEVNULL).returncode == 0

def lire_mdp():
    mdp = {}
    if os.path.exists(PWD_FILE):
        for ligne in open(PWD_FILE):
            ligne = ligne.strip()
            if ligne and ":" in ligne and not ligne.startswith("#"):
                u, p = ligne.split(":", 1)
                mdp[u] = p
    return mdp

def compte_samba_existe(nom):
    out = subprocess.run(["pdbedit", "-L"], capture_output=True, text=True).stdout
    return any(l.split(":")[0] == nom for l in out.splitlines())

def bloc_partage(nom, p):
    if nom == "homes":
        return ("[homes]\n   path = /srv/samba/homes/%S\n   valid users = %S\n"
                "   read only = no\n   browseable = no\n   guest ok = no\n"
                "   create mask = 0600\n   directory mask = 0700\n")
    acces = p["acces"]
    lignes = [f"[{nom}]", f"   path = {p['chemin']}",
              "   valid users = " + " ".join("@" + g for g in acces),
              "   read only = yes"]
    ecr = ["@" + g for g, niveau in acces.items() if niveau == "ecriture"]
    if ecr:
        lignes.append("   write list = " + " ".join(ecr))
    lignes += ["   guest ok = no", "   browseable = yes",
               "   create mask = 0660", "   directory mask = 2770"]
    if p.get("chiffrement"):
        lignes.append("   smb encrypt = required")
    return "\n".join(lignes) + "\n"

def main():
    if os.geteuid() != 0:
        sys.exit("Lance ce script avec sudo.")
    spec = yaml.safe_load(open(SPEC))
    mdp = lire_mdp()

    for g in spec["groupes"]:
        if not ok(["getent", "group", g]):
            run(["groupadd", g]); print(f"groupe créé : {g}")
        else:
            print(f"groupe déjà présent : {g}")

    os.makedirs("/srv/samba/homes", exist_ok=True)
    for u in spec["utilisateurs"]:
        nom = u["nom"]
        if not ok(["id", nom]):
            run(["useradd", "-m", "-d", f"/srv/samba/homes/{nom}",
                 "-s", "/usr/sbin/nologin", nom])
            print(f"utilisateur créé : {nom}")
        run(["usermod", "-aG", ",".join(u["groupes"]), nom])
        run(["chown", f"{nom}:{nom}", f"/srv/samba/homes/{nom}"])
        os.chmod(f"/srv/samba/homes/{nom}", 0o700)
        if not compte_samba_existe(nom):
            p = mdp.get(nom) or getpass.getpass(f"Mot de passe Samba pour {nom} : ")
            run(["smbpasswd", "-a", "-s", nom], input=f"{p}\n{p}\n")
            print(f"compte Samba créé : {nom}")
        else:
            print(f"compte Samba déjà présent : {nom}")

    blocs = []
    for nom, p in spec["partages"].items():
        if nom != "homes":
            ch = p["chemin"]
            os.makedirs(ch, exist_ok=True)
            groupe = next(iter(p["acces"]))
            run(["chown", f"root:{groupe}", ch])
            os.chmod(ch, 0o2770)
        blocs.append(bloc_partage(nom, p))

    if os.path.exists(SMB_CONF) and not os.path.exists(SMB_CONF + ".orig"):
        shutil.copy(SMB_CONF, SMB_CONF + ".orig")
    ancien = open(SMB_CONF).read() if os.path.exists(SMB_CONF) else ""
    open(SMB_CONF, "w").write(GLOBAL + "\n" + "\n".join(blocs))
    if not ok(["testparm", "-s"]):
        open(SMB_CONF, "w").write(ancien)
        sys.exit("smb.conf invalide : ancien fichier restauré.")
    run(["systemctl", "enable", "--now", "smbd"])
    run(["systemctl", "restart", "smbd"])
    print("Samba configuré et redémarré.")

main()
