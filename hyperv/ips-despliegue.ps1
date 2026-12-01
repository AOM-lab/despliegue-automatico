# Escribe para Ansible:
#  - la IP del Default Switch de cada maquina encendida. Durante el despliegue,
#    ANS01 llega a las demas por el Default Switch (tarjeta de aprovisionamiento).
#    Esas IP cambian, por eso se generan.
#  - que complementos de la fase 2 (opcionales) existen, con sus grupos de Ansible.
#    Solo las que existen entran en el inventario; sus datos estan en host_vars/.
param(
    [string]$Salida = (Join-Path $PSScriptRoot '..\ansible\group_vars\all\ips_despliegue.yml'),
    [string]$Fase3  = (Join-Path $PSScriptRoot '..\ansible\inventario-fase3.yml')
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

# Grupo de Ansible de cada complemento de la fase 2
$grupos = [ordered]@{
    PC02 = 'equipos'
    PC03 = 'equipos'
    WEB01 = 'linux'
}
$porGrupo = [ordered]@{}
foreach ($nombre in $grupos.Keys) {
    if (Get-VM -Name $nombre -ErrorAction SilentlyContinue) {
        $porGrupo[$grupos[$nombre]] += @($nombre)
    }
}
$lineas = @('# Generado por hyperv/ips-despliegue.ps1. No se sube a Git.')
if ($porGrupo.Count -eq 0) {
    $lineas += 'all: {}'
}
else {
    $lineas += 'all:', '  children:'
    foreach ($g in $porGrupo.Keys) {
        $lineas += "    ${g}:", '      hosts:'
        foreach ($n in $porGrupo[$g]) { $lineas += "        ${n}: {}" }
    }
}
$lineas | Set-Content -Encoding ascii $Fase3
Write-Host "Complementos en el inventario: $(if ($porGrupo.Count) { ($porGrupo.Values | ForEach-Object { $_ }) -join ', ' } else { 'ninguna' })"
