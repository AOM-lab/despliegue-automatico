# Crea FW01 (OPNsense) a partir de la plantilla de Packer, con sus 7 tarjetas de red.
# El orden en que se crean las tarjetas es el orden hn0..hn6 dentro de OPNsense
# (comprobado por MAC en la prueba manual). Idempotente: si FW01 existe, no hace nada.
$ErrorActionPreference = 'Stop'

$nombre    = 'FW01'
$carpeta   = 'C:\lab\VMs'
$plantilla = Join-Path $PSScriptRoot '..\packer\opnsense\output-opnsense-267\Virtual Hard Disks\packer-opnsense-267.vhdx'
$disco     = Join-Path $carpeta "$nombre\$nombre.vhdx"

# Tarjetas en orden. MAC fijas con el prefijo de Hyper-V (00-15-5D), fuera del
# rango que Hyper-V reparte solo en este equipo (00-15-5D-01-xx-xx)
$tarjetas = @(
    @{ Nombre = 'WAN';              Switch = 'Default Switch';   MAC = '00155D0A0100' }  # hn0
    @{ Nombre = 'LAB-Servidores';   Switch = 'LAB-Servidores';   MAC = '00155D0A0110' }  # hn1
    @{ Nombre = 'LAB-Trabajadores'; Switch = 'LAB-Trabajadores'; MAC = '00155D0A0120' }  # hn2
    @{ Nombre = 'LAB-Gestion';      Switch = 'LAB-Gestion';      MAC = '00155D0A0130' }  # hn3
    @{ Nombre = 'LAB-Copias';       Switch = 'LAB-Copias';       MAC = '00155D0A0140' }  # hn4
    @{ Nombre = 'LAB-DMZ';          Switch = 'LAB-DMZ';          MAC = '00155D0A0150' }  # hn5
    @{ Nombre = 'LAB-Externa';      Switch = 'LAB-Externa';      MAC = '00155D0A0160' }  # hn6
)

if (Get-VM -Name $nombre -ErrorAction SilentlyContinue) {
    Write-Host "$nombre ya existe. No se toca."
    return
}
if (-not (Test-Path $plantilla)) {
    throw "No encuentro la plantilla: $plantilla"
}

# Copia completa del disco de la plantilla (la plantilla queda intacta)
New-Item -ItemType Directory -Force (Split-Path $disco) | Out-Null
Copy-Item $plantilla $disco

# Gen2 sin Secure Boot (OPNsense en Hyper-V), 3 GB fijos (minimo del instalador), 1 CPU
New-VM -Name $nombre -Generation 2 -MemoryStartupBytes 3GB -VHDPath $disco -Path $carpeta | Out-Null
Set-VMFirmware  -VMName $nombre -EnableSecureBoot Off
Set-VMProcessor -VMName $nombre -Count 1
Set-VMMemory    -VMName $nombre -DynamicMemoryEnabled $false
Set-VM          -Name   $nombre -AutomaticCheckpointsEnabled $false
# Sin sincronizacion de hora de Hyper-V: FW01 es la fuente de hora del lab y la
# toma de internet por NTP. Si no, Hyper-V le impone la hora del equipo anfitrion.
# Se busca por su Id, porque el nombre del servicio sale traducido.
Get-VMIntegrationService -VMName $nombre |
    Where-Object Id -like '*2497F4DE-E9FA-4204-80E4-4B75C46419C0' |
    Disable-VMIntegrationService

# New-VM crea una tarjeta sin conectar: se quita y se crean las 7 en orden
Get-VMNetworkAdapter -VMName $nombre | Remove-VMNetworkAdapter
foreach ($t in $tarjetas) {
    Add-VMNetworkAdapter -VMName $nombre -Name $t.Nombre -SwitchName $t.Switch -StaticMacAddress $t.MAC
}

Set-VMFirmware -VMName $nombre -FirstBootDevice (Get-VMHardDiskDrive -VMName $nombre)
Start-VM -Name $nombre

Write-Host "$nombre creado y arrancado:"
Get-VMNetworkAdapter -VMName $nombre | Select-Object Name, SwitchName, MacAddress | Format-Table -AutoSize
