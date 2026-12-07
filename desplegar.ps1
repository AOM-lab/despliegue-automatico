# Despliegue del lab AOM-Technologies por fases. Cada fase incluye las anteriores:
# primero la empresa existe, despues trabaja y, por ultimo, se expone.
#
#   .\desplegar.ps1 -Fase 1                      fase 1 (nucleo), unos 27 GB de RAM
#   .\desplegar.ps1                              fases 1 y 2 (servicios), unos 42 GB (por defecto)
#   .\desplegar.ps1 -Complementos PCs,Web,Kali   fases 1, 2 y 3: ademas, los complementos indicados
#   .\desplegar.ps1 -SinCerrar                   deja conectadas las tarjetas del Default Switch
#
# Fase 1, nucleo (la empresa existe): FW01, ANS01, DC01, DC02, ADM01, PC01 y
#   MON01. Red segmentada, dominio con dos DC, DHCP, usuarios, GPO y Wazuh.
# Fase 2, servicios (la empresa trabaja): CA01, FS01, DB01, APP01 y BKP01. PKI,
#   carpetas por departamento, plataforma de trazabilidad y copias de seguridad.
# Fase 3, complementos (la empresa se expone; opcionales): PCs (PC02 y PC03),
#   Web (WEB01, portal de clientes en la DMZ, publicado en la red Externa) y
#   Kali (atacante en la red Externa; necesita Vagrant 2.4.8 o posterior).
#
# Requisitos: PowerShell como administrador, en la carpeta del repositorio;
# boxes registradas (aom/ubuntu-2404, aom/windows-server-2022, aom/windows-11)
# y plantilla de FW01 fabricada con Packer. Se puede relanzar si algo falla:
# cada paso comprueba lo que ya esta hecho. Tambien sirve para ampliar un lab
# ya desplegado (de la fase 1 a la 2, por ejemplo) sin borrarlo.
param(
    [ValidateSet(1, 2, 3)]
    [int]$Fase = 2,
    [ValidateSet('PCs', 'Web', 'Kali')]
    [string[]]$Complementos = @(),
    [switch]$SinCerrar
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$inicio = Get-Date

# Los complementos son la fase 3, y la fase 3 se apoya en la 2 (WEB01 publica APP01)
if ($Complementos -and $Fase -lt 3) { $Fase = 3 }
if ($Fase -eq 3 -and -not $Complementos) { throw 'La fase 3 son los complementos: indica cuales con -Complementos PCs,Web,Kali' }
Write-Host "Despliegue de la fase $Fase$(if ($Complementos) { " (complementos: $($Complementos -join ', '))" })" -ForegroundColor Cyan

function Paso([string]$texto) {
    Write-Host "`n=== $texto ($((Get-Date).ToString('HH:mm'))) ===" -ForegroundColor Cyan
}
function Comprobar([string]$que) {
    if ($LASTEXITCODE -ne 0) { throw "Fallo: $que (codigo $LASTEXITCODE)" }
}
# (Nombre distinto de "vagrant": PowerShell no distingue mayusculas y la
# funcion se llamaria a si misma)
function Invoke-Vagrant {
    $t = Get-Date
    vagrant @args
    Comprobar "vagrant $args"
    Duracion $t "vagrant $($args -join ' ')"
}
# Cuanto ha tardado cada paso
function Duracion([datetime]$desde, [string]$que) {
    Write-Host ("  -> {0}: {1:N1} min" -f $que, ((Get-Date) - $desde).TotalMinutes) -ForegroundColor DarkCyan
}
# IP de cada VM en el Default Switch y copia de la carpeta ansible a ANS01
function Actualizar-Ansible {
    .\hyperv\ips-despliegue.ps1
    Invoke-Vagrant provision ANS01 --provision-with 'limpiar-ansible,copiar-ansible'
}
# Los playbooks son idempotentes: si uno falla por un corte puntual (por
# ejemplo, WinRM recien arrancada la VM), se reintenta hasta 3 veces
function Playbook([string]$argumentos) {
    $t = Get-Date
    for ($intento = 1; $intento -le 3; $intento++) {
        Write-Host "ansible-playbook $argumentos (intento $intento)" -ForegroundColor Yellow
        vagrant ssh ANS01 -c "cd ~/ansible && ansible-playbook $argumentos"
        if ($LASTEXITCODE -eq 0) { Duracion $t $argumentos; return }
        if ($intento -lt 3) {
            Write-Host "Ha fallado. Se reintenta en 60 segundos." -ForegroundColor Red
            Start-Sleep -Seconds 60
        }
    }
    Comprobar "ansible-playbook $argumentos"
}

Paso 'Requisitos'
$boxes = vagrant box list
foreach ($b in 'aom/ubuntu-2404', 'aom/windows-server-2022', 'aom/windows-11', 'aom/windows-11-adm') {
    if (-not ($boxes -match "^$([regex]::Escape($b)) ")) { throw "Falta la box $b (vagrant box add)" }
}
# Si el lab ya estaba desplegado y cerrado (por ejemplo, para pasar de la fase 1
# a la 2), se vuelven a conectar sus tarjetas de aprovisionamiento. En un
# despliegue desde cero no hay maquinas y no hace nada. Al final se cierra otra vez.
.\hyperv\aprovisionamiento.ps1 -Conectar -Maquinas 'DC01', 'DC02', 'ADM01', 'PC01', 'MON01', 'CA01', 'FS01', 'DB01', 'APP01', 'BKP01', 'PC02', 'PC03', 'WEB01', 'KALI'

Paso 'Redes y FW01'
.\hyperv\redes.ps1
.\hyperv\crear-fw01.ps1

Paso 'ANS01 (Ansible)'
Invoke-Vagrant up ANS01
Actualizar-Ansible
Playbook 'ans01-red.yml'

Paso 'Configuracion de FW01'
# Recien creado, FW01 solo responde por su WAN; ya configurado, por GESTION
$gestion = vagrant ssh ANS01 -c "nc -z -w 5 10.10.30.1 22 && echo SI || echo NO"
if ($gestion -match 'SI') {
    Playbook 'fw01-config.yml'
}
else {
    $limite = (Get-Date).AddMinutes(10)
    do {
        Start-Sleep -Seconds 10
        $wan = (Get-VMNetworkAdapter -VMName FW01 -Name WAN).IPAddresses |
               Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+$' } | Select-Object -First 1
    } until ($wan -or (Get-Date) -gt $limite)
    if (-not $wan) { throw 'FW01 no tiene IP en la WAN tras 10 minutos' }
    Playbook "fw01-config.yml -e fw01_ip=$wan"
}

Paso 'DC01: bosque aomtech.lab'
Invoke-Vagrant up DC01
Actualizar-Ansible
Playbook 'ad-dominio.yml --limit DC01'

Paso 'DC02: segundo controlador'
Invoke-Vagrant up DC02
Actualizar-Ansible
Playbook 'ad-dominio.yml --limit DC02'
Playbook 'ad-dominio.yml'

Paso 'DHCP'
Playbook 'dhcp.yml'

Paso 'Usuarios y grupos'
Playbook 'usuarios.yml'

$maquinasFase1 = 'MON01', 'ADM01', 'PC01'
$maquinasFase2 = 'CA01', 'FS01', 'DB01', 'APP01', 'BKP01'
$resto = if ($Fase -ge 2) { $maquinasFase1 + $maquinasFase2 } else { $maquinasFase1 }
Paso "Resto de maquinas: $($resto -join ', ')"
Invoke-Vagrant up @resto
Actualizar-Ansible
if ($Fase -ge 2) {
    # Con las maquinas de la fase 2 en el inventario, FW01 abre sus reglas
    # (carpetas, plataforma, base de datos y copias)
    Playbook 'fw01-config.yml'
}
Playbook 'mon01.yml'
Playbook 'equipos.yml'

Paso 'Directivas (contrasenas, auditoria y GPO)'
Playbook 'directivas.yml'

if ($Fase -ge 2) {
    Paso 'Fase 2. CA01: autoridad de certificacion y certificados de los DC'
    Playbook 'ca01.yml'

    Paso 'Fase 2. FS01: carpetas por departamento'
    Playbook 'fs01.yml'

    Paso 'Fase 2. DB01: base de datos de trazabilidad'
    Playbook 'db01.yml'

    Paso 'Fase 2. APP01: plataforma de trazabilidad'
    Playbook 'app01.yml'

    Paso 'Fase 2. BKP01: copias de seguridad'
    Playbook 'bkp01.yml'
    Playbook 'copias.yml'
}

if ($Complementos -contains 'PCs') {
    Paso 'Fase 3 (complementos): PC02 y PC03'
    Invoke-Vagrant up PC02 PC03
    Actualizar-Ansible
    Playbook 'equipos.yml'
}

if ($Complementos -contains 'Web') {
    Paso 'Fase 3 (complementos): WEB01, portal de clientes'
    Invoke-Vagrant up WEB01
    Actualizar-Ansible
    # Con WEB01 en el inventario, FW01 abre sus reglas y publica el 443
    Playbook 'fw01-config.yml'
    Playbook 'web01.yml'
}

Paso 'Monitorizacion: agentes de Wazuh y Sysmon'
Playbook 'agentes.yml'

Paso 'ADM01: herramientas de administracion (RSAT)'
Playbook 'adm01.yml'
Playbook 'comprobar.yml'

if (-not $SinCerrar) {
    Paso 'Cierre: el trafico pasa por FW01'
    .\hyperv\aprovisionamiento.ps1 -Desconectar
    Actualizar-Ansible
    Playbook 'comprobar.yml'
}

# KALI va la ultima, con el lab ya cerrado: mientras un servidor publicado
# (WEB01) conserva su tarjeta de aprovisionamiento, responde por ella y no por
# FW01, y desde fuera no se llega. Al terminar se le quita tambien a KALI: desde
# la red Externa solo debe ver lo que publica FW01.
if ($Complementos -contains 'Kali') {
    Paso 'Fase 3 (complementos): KALI, atacante en la red Externa'
    Invoke-Vagrant up KALI
    Invoke-Vagrant provision KALI --provision-with red-externa
    if (($Complementos -contains 'Web') -and -not $SinCerrar) {
        Invoke-Vagrant provision KALI --provision-with comprobar
    }
    if (-not $SinCerrar) { .\hyperv\aprovisionamiento.ps1 -Desconectar }
}

Paso "Lab desplegado (fase $Fase) en $([int]((Get-Date) - $inicio).TotalMinutes) minutos"
