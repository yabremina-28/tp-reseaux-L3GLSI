# Ajoute la regle NRPT : les noms .glsi.lan sont resolus par srv (192.168.56.10). Administrateur requis.
if (-not (Get-DnsClientNrptRule | Where-Object Namespace -eq ".glsi.lan")) {
    Add-DnsClientNrptRule -Namespace ".glsi.lan" -NameServers "192.168.56.10" -Comment "TP SMARTTECH"
}
Clear-DnsClientCache
Get-DnsClientNrptPolicy | Where-Object Namespace -eq ".glsi.lan"
