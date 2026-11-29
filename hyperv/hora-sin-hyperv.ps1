# Quita a una VM la sincronizacion de hora de Hyper-V.
# En el lab la hora va por NTP: internet -> FW01 -> DC01 (emulador PDC) -> dominio.
# Si Hyper-V sigue activo, impone la hora del equipo anfitrion (que puede ir
# desfasado) y pisa la del dominio. Se busca por su Id porque el nombre sale
# traducido ("Sincronizacion de hora"). Idempotente.
param(
    [Parameter(Mandatory)][string]$VMName
)
$hora = Get-VMIntegrationService -VMName $VMName |
        Where-Object Id -like '*2497F4DE-E9FA-4204-80E4-4B75C46419C0'
if ($hora.Enabled) {
    $hora | Disable-VMIntegrationService
    Write-Host "$VMName ya no toma la hora de Hyper-V"
}
else { Write-Host "$VMName ya estaba sin la hora de Hyper-V" }
