# Arranca el lab ya desplegado, en orden: primero el firewall y los DC.
# Usa Hyper-V directamente y no "vagrant up": Vagrant volveria a conectar todas
# las tarjetas al Default Switch (si se usa, despues: aprovisionamiento.ps1 -Desconectar).
$orden = 'FW01', 'DC01', 'DC02', 'CA01', 'FS01', 'DB01', 'APP01', 'WEB01', 'BKP01', 'MON01', 'ANS01', 'ADM01', 'PC01', 'PC02', 'PC03'
foreach ($nombre in $orden) {
    $vm = Get-VM -Name $nombre -ErrorAction SilentlyContinue
    # Los complementos de la fase 2 son opcionales: si no existen, no pasa nada
    if (-not $vm) { continue }
    if ($vm.State -ne 'Running') {
        try { Start-VM -Name $nombre -ErrorAction Stop }
        catch {
            # Si no arranca (por ejemplo, falta RAM), se dice y se sigue con las demas
            Write-Host "$nombre NO ha arrancado: $($_.Exception.Message)" -ForegroundColor Red
            continue
        }
        Write-Host "$nombre arrancada"
        # FW01 y los DC tienen que estar listos antes que el resto
        if ($nombre -in 'FW01', 'DC01') { Start-Sleep -Seconds 60 }
    }
    else { Write-Host "$nombre ya estaba encendida" }
}
