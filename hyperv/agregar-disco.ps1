# Anade a una VM un disco de datos (VHDX dinamico) en el controlador SCSI.
# Se puede hacer con la VM encendida (Generacion 2). El disco se guarda junto
# al disco del sistema, asi que se borra con la VM (vagrant destroy).
# Idempotente: si la VM ya lo tiene, no hace nada. Si quedo un disco de una
# VM anterior sin conectar, se borra y se crea uno nuevo (vacio).
param(
    [Parameter(Mandatory)][string]$VMName,
    [Parameter(Mandatory)][int]$GB
)
$vm   = Get-VM -Name $VMName -ErrorAction Stop
$ruta = Join-Path (Split-Path $vm.HardDrives[0].Path) "$VMName-datos.vhdx"
if (Get-VMHardDiskDrive -VMName $VMName | Where-Object Path -eq $ruta) {
    Write-Host "$VMName ya tiene su disco de datos"
    return
}
if (Test-Path $ruta) { Remove-Item $ruta -Force }
New-VHD -Path $ruta -SizeBytes ($GB * 1GB) -Dynamic | Out-Null
Add-VMHardDiskDrive -VMName $VMName -ControllerType SCSI -Path $ruta
Write-Host "Disco de datos anadido: $VMName -> $ruta ($GB GB)"
