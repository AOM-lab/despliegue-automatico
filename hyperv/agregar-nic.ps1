# Conecta la tarjeta "LAB" de una maquina a su red del lab (idempotente).
# Vagrant, en cada "vagrant up", conecta TODAS las tarjetas a su conmutador
# (Set-VagrantVMSwitch), asi que hay que volver a conectarla, no anadir otra.
# -Mac (opcional): MAC fija, para que Ansible identifique la tarjeta dentro de la VM.
param(
    [Parameter(Mandatory)][string]$VMName,
    [Parameter(Mandatory)][string]$SwitchName,
    [string]$Mac
)
$nic = Get-VMNetworkAdapter -VMName $VMName -Name 'LAB' -ErrorAction SilentlyContinue
if (-not $nic) {
    $opciones = @{ VMName = $VMName; SwitchName = $SwitchName; Name = 'LAB' }
    if ($Mac) { $opciones.StaticMacAddress = $Mac }
    Add-VMNetworkAdapter @opciones
    Write-Host "Tarjeta anadida: $VMName -> $SwitchName $Mac"
}
elseif ($nic.SwitchName -ne $SwitchName) {
    $antes = $nic.SwitchName
    Connect-VMNetworkAdapter -VMName $VMName -Name 'LAB' -SwitchName $SwitchName
    Write-Host "Tarjeta reconectada: $VMName -> $SwitchName (Vagrant la habia movido a $antes)"
}
else {
    Write-Host "$VMName ya tiene la tarjeta LAB en $SwitchName"
}