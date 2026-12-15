# Remise en etat du PC : supprime ce que les scripts du TP ont cree. A lancer en administrateur, EN FIN DE TP.
Remove-SmbShare -Name "Direction" -Force -ErrorAction SilentlyContinue
Get-NetFirewallRule -DisplayName "TP SMARTTECH SMB" -ErrorAction SilentlyContinue | Remove-NetFirewallRule
Remove-LocalUser -Name "dg" -ErrorAction SilentlyContinue
Remove-LocalGroup -Name "direction" -ErrorAction SilentlyContinue
Get-DnsClientNrptRule | Where-Object Namespace -eq ".glsi.lan" | Remove-DnsClientNrptRule -Force
Clear-DnsClientCache
Write-Host "Le dossier C:\Direction est conserve : supprime-le a la main si tu n'en as plus besoin."
