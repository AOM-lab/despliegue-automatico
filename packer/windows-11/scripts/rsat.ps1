# Plantilla de ADM01: herramientas de administracion remota (RSAT).
# En Windows 11 son "caracteristicas a peticion" y se descargan de Windows
# Update. Misma lista que ansible/adm01.yml (que en el despliegue solo comprueba).
$ErrorActionPreference = 'Stop'
$herramientas = @(
    'Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0'
    'Rsat.GroupPolicy.Management.Tools~~~~0.0.1.0'
    'Rsat.Dns.Tools~~~~0.0.1.0'
    'Rsat.DHCP.Tools~~~~0.0.1.0'
    'Rsat.ServerManager.Tools~~~~0.0.1.0'
)
foreach ($h in $herramientas) {
    if ((Get-WindowsCapability -Online -Name $h).State -ne 'Installed') {
        Write-Host "Instalando $h"
        Add-WindowsCapability -Online -Name $h | Out-Null
    }
}
$faltan = $herramientas | Where-Object { (Get-WindowsCapability -Online -Name $_).State -ne 'Installed' }
if ($faltan) { throw "No se instalaron: $($faltan -join ', ')" }
Write-Host 'RSAT instaladas'
