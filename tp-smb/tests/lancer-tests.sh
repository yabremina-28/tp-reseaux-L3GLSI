#!/usr/bin/env bash
# Tests automatises SMARTTECH - a lancer depuis cli-linux : bash lancer-tests.sh
exec 2>&1
# Les tests de droits sont GENERES a partir de spec/matrice-droits.yaml
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
YAML="${1:-$DIR/../spec/matrice-droits.yaml}"
SRV=192.168.56.10; WIN=192.168.56.1; CLI=192.168.56.50
FICHIERS=fichiers.glsi.lan; SSHUSER=askee
SECRETS="$HOME/.smarttech-tests.secret"   # hors depot : lignes utilisateur:motdepasse, droits 600
IFACE=$(ip -br a | awk '/192\.168\.56\./{print $1; exit}')
SSHO="-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new"
OK=0; KO=0; SKIP=0

ok(){ printf '  [ OK ] %s\n' "$1"; OK=$((OK+1)); }
ko(){ printf '  [FAIL] %s\n' "$1"; KO=$((KO+1)); }
skip(){ printf '  [SKIP] %s\n' "$1"; SKIP=$((SKIP+1)); }
check(){ local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else ko "$d"; fi; }
has(){ local want="$1"; shift; "$@" 2>/dev/null | grep -qxF "$want"; }

python3 -c 'import yaml' 2>/dev/null || { echo "python3-yaml manquant"; exit 2; }
[[ -f $YAML ]] || { echo "Matrice introuvable : $YAML"; exit 2; }

# ---------- fonctions Samba ----------
smb(){  # smb utilisateur motdepasse partage "commandes" : succes = aucun code d'erreur ni NT_STATUS
  local u="$1" p="$2" sh="$3" cmd="$4" out rc
  if [[ -z $u ]]; then out=$(smbclient "//$FICHIERS/$sh" -N -c "$cmd" 2>&1 </dev/null </dev/null)
  else out=$(PASSWD="$p" smbclient "//$FICHIERS/$sh" -U "$u" -c "$cmd" 2>&1 </dev/null </dev/null); fi
  rc=$?
  [[ $rc -eq 0 && $out != *NT_STATUS* ]]
}
smb_rw(){ local f; f=$(mktemp); echo test > "$f"
  smb "$1" "$2" "$3" "put $f t-$1-$$.txt; ls; del t-$1-$$.txt"; local rc=$?; rm -f "$f"; return $rc; }
smb_ro(){ smb "$1" "$2" "$3" "ls" || return 1
  if smb "$1" "$2" "$3" "put /etc/hostname t-ro-$$.txt"; then smb "$1" "$2" "$3" "del t-ro-$$.txt"; return 1; fi; return 0; }
smb_none(){ ! smb "$1" "$2" "$3" "ls"; }
smb_guest(){ ! smb "" "" "$1" "ls"; }
smb_enc(){  # session chiffree : doit lister le partage SANS erreur NT_STATUS
  local out
  out=$(PASSWD="$2" smbclient "//$FICHIERS/$3" -U "$1" --client-protection=encrypt -c ls 2>&1 </dev/null)
  [[ $? -eq 0 && $out != *NT_STATUS* ]]
}

# ---------- mots de passe (fichier local, jamais dans Git) ----------
declare -A PW
if [[ -f $SECRETS ]]; then while IFS=: read -r u p; do [[ -n $u ]] && PW[$u]=$p; done < "$SECRETS"; fi
getpw(){ local u="$1" p
  [[ -n ${PW[$u]:-} || ! -t 0 ]] && return 0
  read -rsp "Mot de passe Samba de $u (enregistre dans $SECRETS) : " p; echo
  if [[ -n $p ]]; then PW[$u]=$p; ( umask 077; echo "$u:$p" >> "$SECRETS" ); fi
}

# ---------- lecture de la matrice ----------
mapfile -t LINES < <(python3 - "$YAML" <<'PY'
import sys, yaml
spec = yaml.safe_load(open(sys.argv[1]))
rank = {"aucun": 0, "lecture": 1, "ecriture": 2}
names = ["aucun", "lecture", "ecriture"]
users = {u["nom"]: set(u["groupes"]) for u in spec["utilisateurs"]}
def niveau(u, acc):
    return max([rank[l] for g, l in acc.items() if g in users[u]] or [0])
for u in users:
    for nom, p in spec["partages"].items():
        acc = p["acces"]
        if acc == "proprietaire":
            print("HOME", u)
        else:
            print("ACCESS", u, nom, names[niveau(u, acc)])
for nom, p in spec["partages"].items():
    acc = p["acces"]
    qui = "-"
    if acc != "proprietaire":
        for u in users:
            if niveau(u, acc) > 0:
                qui = u; break
    print("ENC", nom, "oui" if p.get("chiffrement") else "non", qui)
PY
)

echo "=============== TESTS SMARTTECH ==============="
echo "== DHCP (Kea) =="
dhcp=$(nmcli -f DHCP4 device show "$IFACE" 2>/dev/null)
dh(){ grep -q "$1" <<<"$dhcp"; }
addr_ok(){ ip -4 -br a | grep -q "$CLI/24"; }
check "adresse $CLI sur $IFACE (reservation)" addr_ok
check "serveur DHCP = srv ($SRV)" dh "dhcp_server_identifier = $SRV"
check "DNS recu par DHCP = $SRV" dh "domain_name_servers = $SRV"
check "domaine recu par DHCP = glsi.lan" dh "domain_name = glsi.lan"

echo "== DNS =="
check "srv.glsi.lan -> $SRV" has "$SRV" dig +short +time=2 +tries=1 srv.glsi.lan
check "pc-win.glsi.lan -> $WIN" has "$WIN" dig +short +time=2 +tries=1 pc-win.glsi.lan
check "cli-linux.glsi.lan -> $CLI" has "$CLI" dig +short +time=2 +tries=1 cli-linux.glsi.lan
check "alias fichiers.glsi.lan -> srv" has "$SRV" dig +short +time=2 +tries=1 fichiers.glsi.lan
check "alias bureau.glsi.lan -> srv" has "$SRV" dig +short +time=2 +tries=1 bureau.glsi.lan
check "inverse $SRV -> srv.glsi.lan" has "srv.glsi.lan." dig +short +time=2 +tries=1 -x $SRV
check "inverse $WIN -> pc-win.glsi.lan" has "pc-win.glsi.lan." dig +short +time=2 +tries=1 -x $WIN
check "inverse $CLI -> cli-linux.glsi.lan" has "cli-linux.glsi.lan." dig +short +time=2 +tries=1 -x $CLI

echo "== SSH =="
pwd_refused(){ local out; out=$(ssh $SSHO -o PubkeyAuthentication=no -o PreferredAuthentications=password $SSHUSER@$SRV true 2>&1); [[ $? -ne 0 && $out == *"Permission denied"* ]]; }
check "connexion SSH par cle vers srv" ssh $SSHO -o PasswordAuthentication=no $SSHUSER@$SRV true
check "mot de passe SSH refuse" pwd_refused

echo "== Ports ouverts =="
port(){ timeout 3 bash -c "exec 3<>/dev/tcp/$1/$2" 2>/dev/null; }
for p in 22 53 445 3389 6080; do check "srv : port $p ouvert" port $SRV $p; done
check "pc-win : port 445 ouvert" port $WIN 445
mount_ok(){ ls /mnt/direction >/dev/null 2>&1; mountpoint -q /mnt/direction; }
check "Direction (pc-win) monte sur /mnt/direction" mount_ok

echo "== Matrice des droits (generee depuis $(basename "$YAML")) =="
for l in "${LINES[@]}"; do
  set -- $l
  case $1 in
    ACCESS)
      u=$2; sh=$3; lvl=$4
      getpw "$u"; p=${PW[$u]:-}
      [[ -z $p ]] && { skip "$u sur $sh : mot de passe inconnu"; continue; }
      case $lvl in
        ecriture) check "$u : lecture + ecriture sur $sh" smb_rw "$u" "$p" "$sh" ;;
        lecture)  check "$u : lecture seule sur $sh" smb_ro "$u" "$p" "$sh" ;;
        *)        check "$u : acces refuse sur $sh" smb_none "$u" "$p" "$sh" ;;
      esac ;;
    HOME)
      u=$2; getpw "$u"; p=${PW[$u]:-}
      [[ -z $p ]] && { skip "$u : mot de passe inconnu (home)"; continue; }
      check "$u : acces a son dossier personnel" smb_rw "$u" "$p" "$u" ;;
  esac
done

echo "== Acces invite (sans identifiants) =="
for l in "${LINES[@]}"; do set -- $l; [[ $1 == ENC ]] && check "invite refuse sur $2" smb_guest "$2"; done

echo "== Chiffrement =="
CONF=$(ssh $SSHO $SSHUSER@$SRV cat /etc/samba/smb.conf 2>/dev/null)
enc_conf(){ awk -v s="[$1]" '$0==s{f=1;next} /^\[/{f=0} f && /smb encrypt *= *required/{r=1} END{exit !r}' <<<"$CONF"; }
not_enc_conf(){ ! enc_conf "$1"; }
for l in "${LINES[@]}"; do
  set -- $l
  [[ $1 == ENC ]] || continue
  sh=$2; chiffre=$3; u=$4
  if [[ $chiffre == oui ]]; then
    check "$sh : chiffrement exige (smb.conf)" enc_conf "$sh"
    if [[ $u != - ]]; then
      getpw "$u"; p=${PW[$u]:-}
      [[ -n $p ]] && check "$sh : session chiffree acceptee ($u)" smb_enc "$u" "$p" "$sh"
    fi
  else
    check "$sh : pas de chiffrement impose (smb.conf)" not_enc_conf "$sh"
  fi
done

echo
echo "=== Resultat : $OK reussis, $KO echecs, $SKIP ignores ==="
[[ $KO -eq 0 ]]
