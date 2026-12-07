# Borra todas las maquinas del lab (para desplegar de cero). Las plantillas
# (boxes, plantilla de FW01) y los conmutadores no se tocan.
param([switch]$Confirmar)
if (-not $Confirmar) { throw 'Esto borra todas las VM del lab. Lanzalo con -Confirmar' }
Set-Location (Join-Path $PSScriptRoot '..')
vagrant destroy -f
if (Get-VM -Name FW01 -ErrorAction SilentlyContinue) {
    Stop-VM -Name FW01 -TurnOff -Force
    Remove-VM -Name FW01 -Force
}
Remove-Item 'C:\lab\VMs\FW01' -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item '.\ansible\group_vars\all\ips_despliegue.yml', '.\ansible\inventario-fases.yml', '.\ansible\inventario-fase3.yml' -ErrorAction SilentlyContinue
Write-Host 'Lab borrado. Para desplegar de nuevo: .\lab.ps1 o .\desplegar.ps1 -Fase 1|2'
