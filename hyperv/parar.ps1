# Apaga el lab de forma ordenada (apagado del sistema, no "desenchufar"):
# primero los equipos, al final los DC y el firewall.
$orden = 'KALI', 'PC03', 'PC02', 'PC01', 'ADM01', 'MON01', 'ANS01', 'BKP01', 'WEB01', 'APP01', 'DB01', 'FS01', 'CA01', 'DC02', 'DC01', 'FW01'
foreach ($nombre in $orden) {
    $vm = Get-VM -Name $nombre -ErrorAction SilentlyContinue
    if ($vm -and $vm.State -eq 'Running') {
        Stop-VM -Name $nombre
        Write-Host "$nombre apagada"
    }
}
