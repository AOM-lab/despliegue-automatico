# Escribe para Ansible la IP del Default Switch de cada maquina encendida.
# Durante el despliegue, ANS01 llega a las demas por el Default Switch
# (tarjeta de aprovisionamiento). Esas IP cambian, por eso se generan.
param(
    [string]$Salida = (Join-Path $PSScriptRoot '..\ansible\group_vars\all\ips_despliegue.yml')
)
$lineas = @('# Generado por hyperv/ips-despliegue.ps1. No se sube a Git.', 'ips_despliegue:')
foreach ($vm in Get-VM | Where-Object State -eq 'Running') {
    $ip = (Get-VMNetworkAdapter -VMName $vm.Name | Where-Object SwitchName -eq 'Default Switch').IPAddresses |
          Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+$' } | Select-Object -First 1
    if ($ip) {
        $lineas += "  $($vm.Name): $ip"
        Write-Host "$($vm.Name): $ip"
    }
}
$lineas | Set-Content -Encoding ascii $Salida
Write-Host "Escrito: $Salida"
