# Anade a una maquina una tarjeta de red en su red del lab (idempotente)
param(
    [Parameter(Mandatory)][string]$VMName,
    [Parameter(Mandatory)][string]$SwitchName
)

$existe = Get-VMNetworkAdapter -VMName $VMName | Where-Object SwitchName -eq $SwitchName
if ($existe) {
    Write-Host "$VMName ya tiene tarjeta en $SwitchName"
} else {
    Add-VMNetworkAdapter -VMName $VMName -SwitchName $SwitchName -Name "LAB"
    Write-Host "Tarjeta anadida: $VMName -> $SwitchName"
}