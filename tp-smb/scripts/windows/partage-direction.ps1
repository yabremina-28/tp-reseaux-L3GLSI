# Cree le partage Direction (Windows -> Linux). A lancer en administrateur.
$groupe = "direction"; $user = "dg"; $chemin = "C:\Direction"

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Lance ce script dans PowerShell en administrateur."
}

if (-not (Get-LocalGroup -Name $groupe -ErrorAction SilentlyContinue)) { New-LocalGroup -Name $groupe -Description "TP SMARTTECH" | Out-Null }
if (-not (Get-LocalUser -Name $user -ErrorAction SilentlyContinue)) {
    $mdp = Read-Host "Mot de passe pour $user" -AsSecureString
    New-LocalUser -Name $user -Password $mdp -PasswordNeverExpires -Description "TP SMARTTECH" | Out-Null
}
if (-not (Get-LocalGroupMember -Group $groupe -Member $user -ErrorAction SilentlyContinue)) { Add-LocalGroupMember -Group $groupe -Member $user }

New-Item -ItemType Directory -Force -Path $chemin | Out-Null
# Droits NTFS : heritage coupe, Administrateurs et SYSTEM en controle total, groupe en modification
icacls $chemin /inheritance:r /grant "*S-1-5-32-544:(OI)(CI)F" "*S-1-5-18:(OI)(CI)F" "${groupe}:(OI)(CI)M" | Out-Null

# Droits de partage : seul le groupe a acces (pas de Everyone)
if (-not (Get-SmbShare -Name "Direction" -ErrorAction SilentlyContinue)) {
    New-SmbShare -Name "Direction" -Path $chemin -FullAccess $groupe | Out-Null
}

# SMBv1 desactive
Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force

# Pare-feu : SMB (445) autorise seulement depuis le reseau 192.168.56.0/24
if (-not (Get-NetFirewallRule -DisplayName "TP SMARTTECH SMB" -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName "TP SMARTTECH SMB" -Direction Inbound -Protocol TCP -LocalPort 445 -RemoteAddress 192.168.56.0/24 -Action Allow | Out-Null
}
Get-SmbShare -Name "Direction"
