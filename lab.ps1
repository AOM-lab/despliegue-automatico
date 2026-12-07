# Menu del lab AOM-Technologies. Solo llama a los scripts que ya existen:
#   desplegar.ps1 (-Fase 1, -Fase 2 o -Complementos), hyperv\arrancar.ps1,
#   hyperv\parar.ps1, hyperv\destruir.ps1 y comprobar.yml (en ANS01).
# Cada fase incluye las anteriores:
#   Fase 1, nucleo: la empresa existe (unos 27 GB de RAM).
#   Fase 2, servicios: la empresa trabaja (unos 42 GB).
#   Fase 3, complementos opcionales (PCs, Web, Kali): la empresa se expone.
# Uso: PowerShell como administrador, en la carpeta del repositorio: .\lab.ps1
Set-Location $PSScriptRoot
$faseDe = @{
    FW01 = 1; ANS01 = 1; DC01 = 1; DC02 = 1; ADM01 = 1; PC01 = 1; MON01 = 1
    CA01 = 2; FS01 = 2; DB01 = 2; APP01 = 2; BKP01 = 2
    PC02 = 3; PC03 = 3; WEB01 = 3; KALI = 3
}

function Preguntar([string]$texto) {
    do { $r = (Read-Host "$texto (s/n)").Trim().ToLower() } until ($r -in 's', 'n')
    return $r -eq 's'
}

function Desplegar-Fase1 {
    Write-Host ''
    Write-Host 'Fase 1, nucleo (la empresa existe): FW01, ANS01, DC01, DC02, ADM01, PC01 y MON01.'
    Write-Host 'Red segmentada, dominio con dos DC, DHCP, usuarios, GPO y Wazuh. Unos 27 GB de RAM.'
    Write-Host 'Si el lab ya existe, no borra nada: solo completa lo que falte de la fase 1.'
    if (Preguntar 'Empezar') { & .\desplegar.ps1 -Fase 1 }
}

function Desplegar-Fase2 {
    Write-Host ''
    Write-Host 'Fases 1 y 2. La fase 2, servicios (la empresa trabaja), anade CA01, FS01, DB01, APP01 y BKP01:'
    Write-Host 'PKI, carpetas por departamento, plataforma de trazabilidad y copias. Unos 42 GB de RAM y alrededor de una hora.'
    Write-Host 'Si ya tienes la fase 1 desplegada, la amplia sin borrarla.'
    if (Preguntar 'Empezar') { & .\desplegar.ps1 -Fase 2 }
}

function Desplegar-Fase3 {
    Write-Host ''
    Write-Host 'Fases 1, 2 y 3: despliega el lab con sus servicios y despues los complementos que elijas.'
    Write-Host 'Complementos:'
    Write-Host '  1. PCs:  PC02 (Desarrollo) y PC03 (Administracion), 8 GB RAM'
    Write-Host '  2. Web:  WEB01, 2 GB RAM'
    Write-Host '  3. Kali: KALI, 3 GB RAM'
    Write-Host '  4. Todos'
    $mapa = @{ '1' = 'PCs'; '2' = 'Web'; '3' = 'Kali' }
    do {
        $numeros = @((Read-Host 'Separa las opciones por comas (ejemplo 1,2)') -split '[,\s]+' | Where-Object { $_ })
        $valido = $numeros.Count -gt 0 -and -not ($numeros | Where-Object { $_ -notin '1', '2', '3', '4' })
        if (-not $valido) { Write-Host 'Solo 1, 2, 3 o 4.' }
    } until ($valido)
    if ($numeros -contains '4') { $numeros = '1', '2', '3' }
    $piezas = @($numeros | Sort-Object -Unique | ForEach-Object { $mapa[$_] })
    Write-Host "Fases 1 y 2 + complementos: $($piezas -join ', ')"
    if (Preguntar 'Empezar') { & .\desplegar.ps1 -Complementos $piezas }
}

function Estado {
    Write-Host ''
    Write-Host 'RAM (GB): la que usa ahora (0 si esta apagada). RAM config.: la que tiene asignada al arrancar.'
    $filas = foreach ($vm in Get-VM | Sort-Object Name) {
        $disco = (Get-VMHardDiskDrive -VMName $vm.Name | Get-VHD | Measure-Object FileSize -Sum).Sum
        [pscustomobject]@{
            Maquina       = $vm.Name
            Fase          = if ($faseDe.ContainsKey($vm.Name)) { $faseDe[$vm.Name] } else { '-' }
            Estado        = $vm.State
            'RAM (GB)'    = [math]::Round($vm.MemoryAssigned / 1GB, 1)
            'RAM config.' = [math]::Round($vm.MemoryStartup / 1GB, 1)
            'Disco (GB)'  = [math]::Round($disco / 1GB, 1)
        }
    }
    $filas | Format-Table -AutoSize | Out-String | Write-Host
    $encendidas = $filas | Where-Object Estado -eq 'Running'
    $os = Get-CimInstance Win32_OperatingSystem
    $c = Get-PSDrive C
    Write-Host ("Encendidas: {0} de {1} maquinas, {2} GB de RAM" -f @($encendidas).Count, @($filas).Count, ($encendidas | Measure-Object 'RAM (GB)' -Sum).Sum)
    Write-Host ("Disco de todas las maquinas: {0} GB (sin las plantillas, que comparten)" -f [math]::Round(($filas | Measure-Object 'Disco (GB)' -Sum).Sum, 1))
    Write-Host ("Este equipo: {0:N1} GB de RAM libres de {1:N1} GB; disco C: {2:N1} GB libres" -f ($os.FreePhysicalMemory / 1MB), ($os.TotalVisibleMemorySize / 1MB), ($c.Free / 1GB))

    # Comprobacion del lab: solo en las maquinas encendidas
    if ($encendidas.Maquina -notcontains 'ANS01') { Write-Host 'ANS01 esta apagada: no se puede comprobar el lab (arrancalo primero).'; return }
    Write-Host ''
    & .\hyperv\ips-despliegue.ps1
    vagrant provision ANS01 --provision-with 'limpiar-ansible,copiar-ansible'
    vagrant ssh ANS01 -c "cd ~/ansible && ansible-playbook comprobar.yml --limit '$($encendidas.Maquina -join ':')'"
}

$maquinas = 'FW01', 'DC01', 'DC02', 'ADM01', 'PC01', 'PC02', 'PC03', 'MON01', 'CA01', 'FS01', 'DB01', 'APP01', 'WEB01', 'BKP01', 'ANS01', 'KALI'
$redesLab = 'LAB-Servidores', 'LAB-Trabajadores', 'LAB-Gestion', 'LAB-Copias', 'LAB-DMZ', 'LAB-Externa'
$boxesLab = 'aom/ubuntu-2404', 'aom/windows-server-2022', 'aom/windows-11', 'aom/windows-11-adm', 'kalilinux/rolling'

function Borrar-Maquinas {
    & .\hyperv\destruir.ps1 -Confirmar | Out-Host
    $quedan = @(Get-VM -ErrorAction SilentlyContinue | Where-Object Name -in $maquinas)
    if ($quedan) {
        Write-Host "No se han podido borrar: $($quedan.Name -join ', '). Revisalas en Hyper-V." -ForegroundColor Red
        return $false
    }
    # Restos en disco: carpetas de Vagrant (discos que no se borraron con la VM) y de FW01
    foreach ($d in '.\.vagrant', 'C:\lab\VMs\FW01') {
        if (Test-Path $d) { Remove-Item $d -Recurse -Force; Write-Host "Borrado: $d" }
    }
    return $true
}

function Borrar-Plantillas-Redes {
    foreach ($b in $boxesLab) {
        if ((vagrant box list) -match "^$([regex]::Escape($b)) ") { vagrant box remove $b --all --force }
    }
    $restos = @(Get-ChildItem .\boxes\*.box -ErrorAction SilentlyContinue) +
              @(Get-ChildItem .\packer\*\output-*, .\packer\*\packer_cache -Directory -ErrorAction SilentlyContinue)
    foreach ($r in $restos) { Remove-Item $r.FullName -Recurse -Force; Write-Host "Borrado: $($r.FullName)" }
    foreach ($n in $redesLab) {
        if (Get-VMSwitch -Name $n -ErrorAction SilentlyContinue) { Remove-VMSwitch -Name $n -Force; Write-Host "Red borrada: $n" }
    }
}

function Eliminar {
    Write-Host ''
    Write-Host '  1. Maquinas del lab, con todo su contenido'
    Write-Host '  2. Todo: maquinas, plantillas y redes de Hyper-V'
    Write-Host '  0. Volver'
    $o = (Read-Host 'Opcion').Trim()
    if ($o -notin '1', '2') { return }
    if ($o -eq '2') { Write-Host 'Para volver a desplegar habra que crear de nuevo las plantillas con Packer. Las ISO se quedan.' -ForegroundColor Yellow }
    if ((Read-Host 'Escribe SI para borrarlo') -cne 'SI') { Write-Host 'No se ha borrado nada.'; return }
    if (-not (Borrar-Maquinas)) { return }
    if ($o -eq '2') { Borrar-Plantillas-Redes }
    Write-Host 'Hecho.' -ForegroundColor Green
}

while ($true) {
    Write-Host ''
    Write-Host '=== Lab AOM-Technologies ===' -ForegroundColor Cyan
    Write-Host '  1. Desplegar fase 1: nucleo (unos 27 GB)'
    Write-Host '  2. Desplegar fases 1 y 2: servicios (unos 42 GB)'
    Write-Host '  3. Desplegar fases 1, 2 y 3: complementos'
    Write-Host '  4. Arrancar el lab'
    Write-Host '  5. Apagar el lab'
    Write-Host '  6. Comprobar estado actual'
    Write-Host '  7. Eliminar el lab'
    Write-Host '  0. Salir'
    switch ((Read-Host 'Opcion').Trim()) {
        '1' { Desplegar-Fase1 }
        '2' { Desplegar-Fase2 }
        '3' { Desplegar-Fase3 }
        '4' { & .\hyperv\arrancar.ps1 }
        '5' { & .\hyperv\parar.ps1 }
        '6' { Estado }
        '7' { Eliminar }
        '0' { return }
        default { Write-Host 'Opcion no valida.' }
    }
}
