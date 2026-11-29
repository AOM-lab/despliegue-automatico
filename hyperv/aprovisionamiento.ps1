# Conecta o desconecta las tarjetas de aprovisionamiento (Default Switch).
#
#   -Desconectar  cierra el despliegue: el trafico de cada maquina pasa por FW01
#   -Conectar     las vuelve a conectar (mantenimiento o nuevo despliegue)
#
# No se tocan: la WAN de FW01 (su salida a internet) ni ANS01 (la entrada desde
# este equipo; no enruta, asi que no es un camino alternativo a FW01).
# La tarjeta queda en la VM, solo se desconecta del conmutador.
param(
    [switch]$Desconectar,
    [switch]$Conectar
)
if ($Desconectar -eq $Conectar) { throw "Indica -Desconectar o -Conectar" }

$excluidas = @('FW01', 'ANS01')
foreach ($vm in Get-VM | Where-Object Name -notin $excluidas) {
    foreach ($nic in Get-VMNetworkAdapter -VMName $vm.Name | Where-Object Name -ne 'LAB') {
        if ($Desconectar -and $nic.SwitchName -eq 'Default Switch') {
            Disconnect-VMNetworkAdapter -VMNetworkAdapter $nic
            Write-Host "$($vm.Name): tarjeta de aprovisionamiento desconectada"
        }
        elseif ($Conectar -and -not $nic.SwitchName) {
            Connect-VMNetworkAdapter -VMNetworkAdapter $nic -SwitchName 'Default Switch'
            Write-Host "$($vm.Name): tarjeta de aprovisionamiento conectada"
        }
    }
}
