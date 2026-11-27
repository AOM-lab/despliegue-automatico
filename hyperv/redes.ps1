# Crea los conmutadores privados del lab en Hyper-V (idempotente)
$redes = [ordered]@{
    "LAB-Servidores"   = "VLAN 10 - 10.10.10.0/24"
    "LAB-Trabajadores" = "VLAN 20 - 10.10.20.0/24"
    "LAB-Gestion"      = "VLAN 30 - 10.10.30.0/24"
    "LAB-Copias"       = "VLAN 40 - 10.10.40.0/24"
    "LAB-DMZ"          = "VLAN 50 - 10.10.50.0/24"
    "LAB-Externa"      = "Externa - 203.0.113.0/24"
}

foreach ($nombre in $redes.Keys) {
    if (Get-VMSwitch -Name $nombre -ErrorAction SilentlyContinue) {
        Write-Host "Ya existe: $nombre"
    } else {
        New-VMSwitch -Name $nombre -SwitchType Private -Notes $redes[$nombre] | Out-Null
        Write-Host "Creado: $nombre"
    }
}

Get-VMSwitch | Select-Object Name, SwitchType, Notes