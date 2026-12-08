# Registro de problemas y soluciones

Apuntes del montaje para el apartado "Problemas encontrados y soluciones" de la
documentacion. Cada entrada: sintoma, causa, como se comprobo y solucion.

## Entorno (Hyper-V)

### 1. VirtualBox en modo tortuga
- **Sintoma:** bloqueos de CPU (soft lockups) en la VM y Packer agotando el tiempo de espera de SSH tras 46 min. Icono de tortuga en VirtualBox.
- **Causa:** Windows tenia activa la seguridad basada en virtualizacion (VBS) e integridad de memoria (HVCI). Hyper-V ocupa la virtualizacion por hardware y VirtualBox pasa a funcionar sobre la API de Hyper-V, mucho mas lento.
- **Comprobacion:** `Win32_DeviceGuard` seguia en estado 2 aun desactivando integridad de memoria, `hypervisorlaunchtype` y la clave del registro.
- **Solucion:** volver a dejar la seguridad de Windows como estaba y pasar el lab a Hyper-V.

### 2. Nombres de tarjetas de red traducidos
- **Sintoma:** la tarjeta que crea Vagrant se llama "Adaptador de red" en un Windows en espanol.
- **Solucion:** en los scripts, localizar las tarjetas por conmutador o por nombre propio ("LAB"), nunca por el nombre por defecto.

### 3. Scripts descargados bloqueados (Mark of the Web)
- **Sintoma:** `crear-fw01.ps1` "no esta firmado digitalmente" y no se ejecuta.
- **Causa:** la directiva RemoteSigned exige firma a los archivos descargados de internet; Windows los marca al descargarlos.
- **Solucion:** comprobar el hash SHA256 del archivo y, si coincide, `Unblock-File` solo a ese archivo. La directiva no se toca.

### 4. Build de Packer interrumpido deja restos
- **Sintoma:** al relanzar, "Output directory exists" o la VM del intento anterior sigue encendida.
- **Causa:** Ctrl+C corta a Packer antes de limpiar.
- **Solucion:** comprobar `Get-VM` y borrar la VM a mano si quedo; lanzar con `packer build -force`.

## ANS01 (Ubuntu + Ansible)

### 5. Ansible de los repositorios de Ubuntu sin soporte
- **Sintoma:** apt instala ansible-core 2.16.3 (paquete de universe).
- **Causa:** ansible-core 2.16 esta fuera de soporte desde julio de 2025; universe no recibe parches de Canonical sin Ubuntu Pro.
- **Solucion:** instalar con pipx. Resultado: Ansible 14.6.0, ansible-core 2.21.6, Python 3.12.3. Fuente: pagina oficial de versiones de Ansible.

### 6. La sesion SSH se corta al aplicar netplan
- **Sintoma:** al ejecutar el playbook de red, la sesion se congela y se cae. eth0 cambia de IP en cada `netplan apply`.
- **Causa:** al reconfigurar eth0, systemd-networkd devuelve la IP al DHCP del Default Switch (DHCP release) y este entrega otra distinta.
- **Comprobacion:** con `SendRelease=no`, `networkctl reconfigure eth0` mantiene la misma IP.
- **Solucion:** en la plantilla de Ubuntu, `/etc/systemd/network/10-netplan-eth0.network.d/no-release.conf` con `[DHCPv4] SendRelease=no`.

### 7. Vagrant mueve la tarjeta del lab en cada arranque
- **Sintoma:** tras `vagrant halt` + `vagrant up`, ANS01 aparece con una tarjeta LAB de mas.
- **Causa:** en el paso "Configuring the VM", Vagrant (`Set-VagrantVMSwitch`) conecta todas las tarjetas de la VM a su conmutador. La tarjeta LAB acaba en el Default Switch y el script anadia otra.
- **Solucion:** `agregar-nic.ps1` busca la tarjeta por su nombre ("LAB"); si existe, la vuelve a conectar a su red en vez de crear otra. La MAC no cambia, asi que Ubuntu la sigue viendo como eth1.

## FW01 (OPNsense)

### 8. Fallo de OPNsense 26.7 con varios procesadores en Hyper-V
- **Causa:** las notas de la 26.7 avisan de "panics" en Hyper-V con mas de un procesador virtual (corregido en 26.7.6/26.7.7).
- **Solucion:** plantilla con 1 procesador y actualizacion a 26.7.10 durante la fabricacion.

### 9. RAM minima de FW01
- **Dato:** la guia de instalacion virtual de OPNsense recomienda al menos 3 GB, y el instalador de la 26.7 avisa por debajo de 3000 MB (`MEM_MIN` en su codigo).
- **Solucion:** FW01 con 3 GB fijos (la documentacion decia 2 GB).

### 10. Teclado en ingles en la consola
- **Sintoma:** `|`, `_` y otros simbolos no salen donde estan en el teclado espanol.
- **Solucion:** contrasenas solo con letras y numeros durante la instalacion; Packer no se ve afectado porque envia las teclas como teclado US.

### 11. Arranque por red (PXE) en la VM de prueba
- **Sintoma:** al quitar la ISO, la VM intenta arrancar por red antes que por el disco.
- **Causa:** orden de arranque de la VM creada a mano.
- **Solucion:** en Packer, `boot_order` con el disco primero: vacio arranca la ISO, instalado arranca el sistema.

### 12. El instalador abortaba con "Partitioning error"
- **Sintoma:** la primera fabricacion con Packer se cancela en el particionado.
- **Causa probable:** una de las flechas no llego como se esperaba (el aviso "Last Chance!" trae NO por defecto). No se pudo confirmar cual.
- **Solucion:** manejar el instalador sin flechas, con los atajos de letra de bsddialog (comprobados en su codigo fuente): `I` (Install UFS), `d` (da0), `y` (YES), `C` (Complete Install).

### 13. El shell de root de FreeBSD no acepta `VAR=valor comando`
- **Sintoma:** "PACKER_BUILDER_TYPE=hyperv-iso: Command not found".
- **Causa:** el shell de root no es POSIX; la documentacion de Packer lo recoge para FreeBSD.
- **Solucion:** `execute_command = "chmod +x {{ .Path }}; env {{ .Vars }} {{ .Path }}"`.

### 14. La actualizacion no se ejecutaba y la sesion se cortaba
- **Sintoma:** `configctl firmware update` responde OK pero la version sigue en 26.7; la sesion SSH de Packer se corta.
- **Causa:** Packer entra en cuanto el SSH responde, pero en el primer arranque `rc.newwanip` reconfigura el SSH al recibir la IP (visto en el log del sistema) y corta la sesion. La orden de actualizar no llego a ejecutarse (no aparece en el log de configd).
- **Solucion:** esperar 2 minutos antes de actualizar, lanzar la actualizacion con el metodo oficial (`configctl firmware update`, en segundo plano) y esperar a que `configctl firmware running` diga `ready`. El build falla si la version sigue en 26.7.
- **Pendiente de explicar:** en el primer intento la VM se reinicio sola durante la actualizacion; no quedo ningun registro de la causa.

### 15. La regla anti-lockout cambia de interfaz
- **Sintoma:** al asignar las 6 redes, se pierde el acceso a la web por la WAN.
- **Causa:** sin interfaz "LAN", OPNsense coloca la regla anti-lockout en la interfaz principal que elige el mismo; con solo la WAN era la WAN, con 7 interfaces paso a SERVIDORES (hn1). Comprobado con `pfctl -sr`.
- **Riesgo:** cualquier equipo de SERVIDORES podia entrar a la administracion del firewall.
- **Solucion:** desactivar el anti-lockout (Firewall > Settings > Advanced, `noantilockout`) y crear reglas propias: desde GESTION a This Firewall, puertos 22 y 443, con registro.

### 16. Huellas SSH al recrear maquinas
- **Causa:** cada FW01 nuevo genera claves SSH nuevas (la plantilla se limpia a proposito); OpenSSH bloquea el login con contrasena si la huella guardada no coincide.
- **Solucion (solo laboratorio):** `host_key_checking = False` y `UserKnownHostsFile=/dev/null` en `ansible.cfg`.

## Plantilla de Windows Server 2022 (Packer)

### 17. Packer no puede crear el CD con el archivo de respuestas
- **Sintoma:** el build se para al preparar `cd_files`.
- **Causa:** en Generacion 2 no hay disquetera; el `autounattend.xml` va en un CD que Packer crea con una herramienta externa (oscdimg, xorriso o mkisofs). En Windows no venia ninguna.
- **Solucion:** instalar las Deployment Tools del Windows ADK (`winget install --id Microsoft.WindowsADK -e --override "/quiet /norestart /features OptionId.DeploymentTools"`) y anadir la carpeta de `oscdimg.exe` al PATH del usuario.

### 18. Sysprep se cortaba a medias
- **Sintoma:** con sysprep como `shutdown_command`, la VM se quedaba encendida sin terminar; PowerShell Direct y la sesion mejorada dejaron de funcionar.
- **Comprobacion:** `setupact.log` terminaba en "Launching task '\Microsoft\Windows\Plug and Play\Sysprep Generalize Drivers'"; `setuperr.log` y `diagerr.xml` vacios.
- **Causa probable:** el proceso de sysprep moria al cerrarse la sesion de WinRM que lo lanzo. No se pudo confirmar.
- **Solucion:** sysprep en un provisionador propio con `/quit` (no apaga) y un bucle que espera a que `ImageState` valga `IMAGE_STATE_GENERALIZE_RESEAL_TO_OOBE`; es el patron que usa la documentacion de Packer para Windows en Azure. Despues el script apaga la VM.

### 19. "Failed to send shutdown command" despues de sysprep
- **Causa:** tras el sysprep, WinRM ya no acepta ordenes nuevas.
- **Solucion:** el script de sysprep apaga la VM el mismo y en Packer `disable_shutdown = true` (Packer solo espera al apagado, `shutdown_timeout = "15m"`).

### 20. Se descomprimio un zip antiguo
- **Sintoma:** los archivos no tenian los cambios nuevos.
- **Causa:** la descarga no habia terminado y `Expand-Archive` uso el zip anterior con el mismo nombre.
- **Solucion:** borrar las descargas antiguas y comprobar el SHA256 de cada archivo antes de usarlo.

## Dominio aomtech.lab (DC01 y DC02)

### 21. La promocion de DC02 fallaba: "helper DC couldn't be contacted"
- **Sintoma:** `microsoft.ad.domain_controller` falla con "DCPromo exited with 53 ... the helper DC DC01.aomtech.lab couldn't be contacted".
- **Comprobacion:** en `C:\Windows\debug\dcpromo.log`, DC02 localiza a DC01 y la autenticacion Kerberos devuelve 0, pero despues "Failed to ldap connect to server DC01.aomtech.lab with error 81" (LDAP_SERVER_DOWN). `nltest /dsgetdc:aomtech.lab` devolvia DC01 con la IP del Default Switch (172.26.160.214). DC01 estaba registrado en DNS con dos IP: 10.10.10.10 y 172.26.160.214. Desde DC02 respondian los puertos 445, 389 y 88 en las dos IP, asi que no quedo demostrado que la IP doble fuera la causa exacta.
- **Descartado:** el firewall de DC01. Su tarjeta LAB estaba en perfil Public, pero las reglas de Active Directory estan activas en todos los perfiles (Any).
- **Solucion:** los pasos de Microsoft para controladores con varias tarjetas, automatizados en `ad-dominio.yml`: la tarjeta de aprovisionamiento no registra su IP en DNS, el servidor DNS escucha solo en la IP del lab y se borran los registros A que no son de la red 10.10.x.x. Con ese cambio la promocion de DC02 funciono a la primera.
- **Fuentes:** Microsoft Learn, "Steps to avoid registering unwanted NICs in DNS on a multihomed domain controller" y "Active Directory communication fails on multihomed domain controllers".

### 22. Restos de la promocion fallida
- **Sintoma:** tras el fallo, Vagrant y PowerShell Direct rechazaban al usuario `vagrant` ("authorization error", "La credencial no es valida"). El equipo aparecia con `Domain: AOMTECH` pero `PartOfDomain: False`.
- **Comprobacion:** PowerShell Direct si entraba con `.\Administrator`. En DC01 habia quedado la cuenta de equipo `CN=DC02,CN=Computers,DC=aomtech,DC=lab`.
- **Solucion:** no reparar la VM: borrar la cuenta de equipo (`Remove-ADComputer`), `vagrant destroy DC02 -f` y volver a crearla. Con plantilla y playbook, recrear tarda minutos.

### 23. Fallos al registrar los registros del DC en DNS
- **Sintoma:** `dcdiag /q` en DC01 muestra errores 0x168E (Netlogon 5774) a las 10:57:34: no se pudieron registrar los SRV y A del dominio (`_ldap._tcp.dc._msdcs`, `_kerberos._tcp`, `gc._msdcs`, etc.).
- **Comprobacion:** tras la promocion, DC01 tenia 127.0.0.1 como DNS en las dos tarjetas, incluida la de aprovisionamiento. Se sospecho que el DNS habia dejado de escuchar en 127.0.0.1 al limitarlo a 10.10.10.10, pero no era asi: `Resolve-DnsName aomtech.lab -Server 127.0.0.1` respondia bien. La causa exacta de los errores queda sin confirmar.
- **Solucion:** configurar el cliente DNS de los DC como recomienda Microsoft (primero el otro DC y despues el propio, con las IP del lab) y forzar el registro con `ipconfig /registerdns` y `nltest /dsregdns`. Despues, `_ldap._tcp.dc._msdcs.aomtech.lab` devuelve DC01 y DC02, y `DC02.aomtech.lab` resuelve solo a 10.10.10.11.

### 24. repadmin /replsummary con "operational errors" 110
- **Sintoma:** ejecutado desde `vagrant winrm`, `repadmin /replsummary` da 0 fallos de replicacion pero "110 - DC0x.aomtech.lab" para el otro controlador.
- **Causa probable:** doble salto de credenciales. La sesion de WinRM se autentica con NTLM y no puede reenviar las credenciales a un segundo equipo, asi que repadmin no puede consultar al otro DC. Se comprueba ejecutando repadmin en cada DC sobre si mismo.

## Hora del dominio

### 25. El reloj del equipo anfitrion iba 18 segundos adelantado
- **Sintoma:** DC01 configurado para tomar la hora de FW01 respondia "no time data was available" y seguia con "Local CMOS Clock". En FW01, `ntpq -pn` daba un desfase de unos -17 960 ms con todos los servidores de internet (`leap=11, stratum=16`, sin sincronizar).
- **Comprobacion:** `w32tm /stripchart /computer:time.windows.com` en el anfitrion: -17,97 s. El anfitrion nunca se habia sincronizado ("Ultima sincronizacion: sin especificar"); su servicio de hora tiene el puerto 123 (svchost) y el peer aparece activo pero sin respuestas, mientras `stripchart` (otro puerto de origen) si recibe la hora. Causa del bloqueo sin confirmar (probablemente fuera del equipo).
- **Causa en el lab:** el servicio de sincronizacion de hora de Hyper-V copia la hora del anfitrion a las VM. FW01, DC01 y DC02 heredaban el adelanto.
- **Solucion:** quitar la sincronizacion de hora de Hyper-V a FW01 (`crear-fw01.ps1`) y a los DC (`hyperv/hora-sin-hyperv.ps1`, lanzado por Vagrant tras cada `up`). Se localiza por su Id (`2497F4DE-E9FA-4204-80E4-4B75C46419C0`) porque el nombre sale traducido. En DC01, ademas, el proveedor `VMICTimeProvider` desactivado (recomendacion de Microsoft para el PDC del bosque). Cadena de hora: internet -> FW01 (ntpd) -> DC01 -> DC02 y resto del dominio.
- **Resultado:** FW01 sincronizado (`leap=00, stratum=2`); DC01 con origen `10.10.10.1,0x8`; DC02 con origen `DC01.aomtech.lab`.

### 26. DC01 corrige la hora poco a poco
- **Sintoma:** con el origen ya bien, DC01 seguia a -12 s de internet varios minutos despues.
- **Causa:** comportamiento documentado de W32Time. Si el desfase es menor que `MaxAllowedPhaseOffset` (300 s en equipos del dominio), ajusta el reloj gradualmente en vez de saltar; solo salta si lo supera. 18 s se corrigen de forma gradual.
- **Solucion:** ninguna, esperar. Fuente: Microsoft Learn, "Windows Time Service Tools and Settings".

## DHCP

### 27. La conmutacion por error del DHCP no se creaba, pero Ansible decia "changed"
- **Sintoma:** `dhcp.yml` termina sin errores, pero `Get-DhcpServerv4Failover` no devuelve nada y DC02 no tiene el ambito.
- **Comprobacion:** lanzado a mano en DC01, `Add-DhcpServerv4Failover ... -SharedSecret` pide confirmacion: "The shared secret is not encrypted across process boundaries... Do you want to perform this action?". En Ansible nadie puede contestar y el comando falla. Al confirmar a mano se crea en estado Normal.
- **Solucion:** `-Force` en `Add-DhcpServerv4Failover` (segun Microsoft, quita la confirmacion que provoca `-SharedSecret`). `Add-DhcpServerv4FailoverScope` no tiene `-Force`: lleva `-Confirm:$false`.

### 28. win_powershell no marcaba como fallida una tarea con errores
- **Causa:** por defecto, `ansible.windows.win_powershell` solo falla con errores que interrumpen el script; los demas errores se guardan en la salida y la tarea sigue (por eso el punto 27 aparecio como "changed").
- **Solucion:** `module_defaults` con `error_action: stop` en todos los playbooks de Windows: cualquier error para la tarea.

### 29. El ambito DHCP se habia creado sin opciones
- **Sintoma:** al activar `error_action: stop` (punto 28), `dhcp.yml` falla en `Set-DhcpServerv4OptionValue`: "Cannot convert value \"\\1\" to type System.Net.IPAddress".
- **Causa:** la lista de servidores DNS se construia con `regex_replace` y en Ansible llegaba como `'\1','\1'`. En la primera ejecucion el error paso sin aviso y el ambito quedo sin puerta de enlace, DNS ni dominio. PC01 funcionaba porque Ansible le pone la ruta y el DNS directamente.
- **Solucion:** pasar las listas como texto y separarlas en PowerShell (`'a,b'.Split(',')`), sin `regex_replace`.

## MON01 (Wazuh)

### 30. El disco de la plantilla de Ubuntu no daba para Wazuh
- **Comprobacion:** la plantilla tiene un disco de 40 GB, pero `/` solo ocupaba 18,5 GB (LVM, con 18,5 GB libres en el grupo `ubuntu-vg`). Recien instalado Wazuh, `/` quedaba al 61 % de 37 GB. `du` mostro 13 GB en `/var/ossec/queue/vd`: la base de datos de la deteccion de vulnerabilidades (no son temporales; `vd_updater/tmp` estaba vacio).
- **Dato:** Wazuh recomienda 4 vCPU, 8 GB y 50 GB de almacenamiento para 1-25 agentes (quickstart oficial). El indexador deja de asignar indices nuevos al 85 % de disco.
- **Solucion:** segundo disco de 40 GB anadido en caliente desde Hyper-V (`hyperv/agregar-disco.ps1`, lanzado por Vagrant) y sumado a `/` con LVM (`community.general.lvg` y `lvol`). Resultado: 76 GB, 29 % usado. Ademas, `apt-get clean` tras la instalacion.

### 31. Contrasena de admin de Wazuh distinta en cada despliegue
- **Causa:** el asistente oficial (`wazuh-install.sh -a`) genera contrasenas aleatorias.
- **Solucion:** fijarla con la herramienta oficial (`wazuh-passwords-tool.sh -u admin -p ...`), solo si la de `credenciales.yml` no funciona ya, y comprobar despues que Filebeat sigue conectando con el indexador (`filebeat test output`).

## Cierre del despliegue

### 32. Ansible por la red del lab
- **Situacion:** durante el despliegue, Ansible entra por la tarjeta del Default Switch de cada VM. Al cerrarlo (`hyperv/aprovisionamiento.ps1 -Desconectar`) esas tarjetas se desconectan y todo pasa por FW01.
- **Solucion:**
  - El inventario usa la IP del Default Switch si existe y, si no, la IP del lab; PC01 (DHCP) por su nombre en el DNS del dominio.
  - Regla de firewall de Windows propia para WinRM (5985-5986) solo desde la red de Gestion, en cualquier perfil: en DC01 la tarjeta LAB aparecia como red Public y la regla estandar de WinRM limita el perfil Public a la subred local.
  - ANS01 conserva su tarjeta del Default Switch: es la unica entrada desde el equipo anfitrion (vagrant ssh y copia de la carpeta ansible). No enruta, asi que no es un camino alternativo a FW01.
- **Comprobacion:** `comprobar.yml` por la red del lab: todas las maquinas responden, con DNS del dominio e internet por FW01, y todos los playbooks dan `changed=0`.

## Script maestro (desplegar.ps1)

### 33. Lista de PowerShell al pasar argumentos a una funcion
- **Sintoma:** "The machine with the name 'copiar-ansible' was not found".
- **Causa:** en PowerShell, `limpiar-ansible,copiar-ansible` sin comillas es una lista. Escrito en la consola, llega bien a `vagrant`; pasado a traves de una funcion (`@args`), se separa en dos argumentos.
- **Solucion:** entre comillas: `'limpiar-ansible,copiar-ansible'`.

### 34. Corte de WinRM en DC01 recien creado
- **Sintoma:** al instalar el rol AD DS en el despliegue de cero, "Bad HTTP response returned from server. Code 400" y "Failed to cleanup running WinRM command". Al relanzar, el mismo paso funciono.
- **Causa:** sin confirmar. En foros de Ansible aparece como corte puntual de WinRM sin causa unica. En este caso el playbook empezo segundos despues del primer arranque de DC01.
- **Solucion:** los playbooks son idempotentes, asi que `desplegar.ps1` reintenta cada uno hasta 3 veces (60 s entre intentos).

### 35. Despliegue completo de cero
- **Resultado:** `hyperv/destruir.ps1 -Confirmar` y `desplegar.ps1` levantan la fase 1 completa (FW01, ANS01, DC01, DC02, DHCP, MON01, ADM01 y PC01), comprueban el lab y cierran el despliegue. Medido: de 16:54 a 17:41 (47 minutos) incluyendo las dos paradas de los puntos 33 y 34; el relanzamiento final, de 17:08 a 17:41 (33 minutos), sin ningun reintento.

## Identidad (usuarios y grupos)

### 36. Comillas en un comando ad hoc de Ansible
- **Sintoma:** al comprobar los usuarios con `ansible DC01 -m ansible.windows.win_powershell -a "..."`, el comando fallaba por las comillas: bash, Ansible y PowerShell interpretan cada uno las suyas.
- **Solucion:** las comprobaciones que no caben en una linea van en un playbook propio (`ad-resumen.yml`): cuantos usuarios hay, cuantos miembros tiene cada grupo y quien esta en Domain Admins.

### 37. git dentro de ANS01
- **Sintoma:** `git add` dentro de ANS01 fallaba.
- **Causa:** la carpeta `~/ansible` de ANS01 es una copia (provisionador `copiar-ansible`), no el repositorio.
- **Solucion:** los cambios se editan y se suben siempre desde `C:\lab\DespliegueAuto` en el equipo anfitrion; despues se copian a ANS01 con `vagrant provision ANS01 --provision-with 'limpiar-ansible,copiar-ansible'`.

## Directivas

### 38. Politica de contrasenas con PSO
- **Decision:** la politica de contrasenas y de bloqueo (12 caracteres, historial 24, 90 dias, bloqueo a los 5 intentos durante 15 minutos) se aplica con una PSO (`New-ADFineGrainedPasswordPolicy`) sobre Domain Users, con precedencia 10, y no cambiando la Default Domain Policy.
- **Comprobacion:** `Get-ADUserResultantPasswordPolicy ruben.castillo` devuelve la PSO (`directivas-comprobar.yml`).

### 39. Auditoria avanzada en una GPO
- **Problema:** `microsoft.ad.gpo` solo crea y enlaza GPO, y no hay cmdlet oficial para escribir la auditoria avanzada dentro de una GPO.
- **Solucion:** el mismo metodo que usa el modulo DefenderForIdentity de Microsoft: `audit.csv` en SYSVOL (`Machine\Microsoft\Windows NT\Audit`), las extensiones de auditoria en `gPCMachineExtensionNames` y la version de la GPO subida en AD y en `GPT.INI`. Los GUID de cada subcategoria se leen de `auditpol /list /subcategory:* /v`.
- **Comprobacion:** `auditpol /get /subcategory:Logon` en los equipos del dominio devuelve "Success and Failure".

## Monitorizacion (Wazuh y Sysmon)

### 40. Sysmon "fallaba" al lanzarlo desde PowerShell
- **Sintoma:** `NativeCommandError` en la linea de `Sysmon64.exe -accepteula -i`.
- **Causa:** Sysmon escribe su cabecera por stderr y Windows PowerShell 5.1, ejecutado por WinRM, convierte esa salida en un error; con `error_action: stop` la tarea se corta.
- **Solucion:** Sysmon se lanza con `ansible.windows.win_command`, que solo mira el codigo de salida.

### 41. Primera instalacion de Sysmon fallida en Windows 11
- **Sintoma:** en ADM01 y PC01, `wevtutil.exe returned failure / Event manifest installation failed with last error: The operation completed successfully` (codigo 13). En DC01 y DC02 (Windows Server 2022) no paso.
- **Causa:** sin causa oficial. Esta descrito en Microsoft Q&A en Windows Server 2025: falla el primer intento y el segundo funciona.
- **Solucion:** la tarea de instalacion reintenta hasta 3 veces, con 15 s entre intentos.

### 42. El agente de Wazuh no leia el canal de Sysmon
- **Sintoma:** Sysmon registraba cientos de eventos, pero en MON01 no habia ninguna alerta de Sysmon. En el log del agente: `Could not EvtSubscribe() for (Microsoft-Windows-Sysmon/Operational) which returned (15007)`.
- **Causa:** 15007 es `ERROR_EVT_CHANNEL_NOT_FOUND`. El agente recibio la configuracion comun (`agent.conf`) antes de que Sysmon estuviera instalado, y solo se suscribe a los canales al arrancar.
- **Solucion:** en `agentes.yml` Sysmon se instala antes que el agente y, si se instala en un equipo que ya tiene agente, este se reinicia. `agentes-comprobar.yml` revisa la cadena completa: servicio de Sysmon, eventos de los ultimos 10 minutos, errores del agente desde su ultimo arranque y alertas de Sysmon en MON01.
- **Comprobacion:** los 5 agentes activos y alertas de Sysmon de los 4 Windows. Las primeras alertas las provoca el propio Ansible (actividad WinRM desde 10.10.30.30, scripts de PowerShell en carpetas temporales, ejecutables descargados en `C:\Windows\Temp`).

## ADM01 (RSAT)

### 43. Se descomprimio otra vez un zip antiguo
- **Sintoma:** el hash de `adm01.zip` no coincidia y despues `adm01.yml` no existia.
- **Causa:** en Descargas ya habia un `adm01.zip` anterior; el nuevo se guardo con otro nombre y se descomprimio el viejo, que sobrescribio 7 archivos del repositorio.
- **Solucion:** `git restore .` (todo estaba en el ultimo commit), borrar el zip viejo por su hash y descomprimir el bueno. La comprobacion del hash antes de descomprimir es la que lo detecto.

### 44. Las RSAT tardan 35 minutos
- **Sintoma:** `ansible.windows.win_capability` estuvo 35 minutos instalando las 5 herramientas (AD, GPMC, DNS, DHCP y Server Manager).
- **Causa:** en Windows 11 las RSAT son caracteristicas a peticion que se descargan de Windows Update, una a una. En Microsoft Tech Community se describen tiempos de 15 a 30 minutos por herramienta. La alternativa rapida, la ISO "Languages and Optional Features", no esta disponible para la version de evaluacion.
- **Solucion aplicada:** la tarea va como SYSTEM (`become_user: SYSTEM`), porque Windows Update no funciona con el inicio de sesion de red de WinRM. El progreso se puede seguir en `C:\Windows\Logs\CBS\CBS.log`.
- **Pendiente:** meter las RSAT en una plantilla de Packer propia para ADM01, para que el despliegue no repita la espera.

## FS01 (carpetas por departamento)

### 45. Rutas con la barra doble
- **Sintoma:** las carpetas se creaban con rutas como `D:\\Departamentos\\Comercial`.
- **Causa:** `'\\'` de Jinja dentro de una cadena YAML entre comillas dobles acaba como dos barras.
- **Solucion:** una variable `barra: '\'` (comillas simples de YAML, sin escapes) para unir las rutas.

### 46. Agente de FS01 en "Pending" en la comprobacion
- **Sintoma:** `agentes.yml` daba por mala la lista de agentes porque FS01, recien instalado, aparecia como `Pending`.
- **Solucion:** la comprobacion de MON01 reintenta hasta que no queda ningun agente `Never connected`, `Disconnected` ni `Pending`.

## CA01 y certificados

### 47. Tareas delegadas en CA01 que se conectaban a DB01
- **Sintoma:** al pedir el certificado de DB01, la tarea delegada en CA01 (`delegate_to`) intentaba conectar con la IP de DB01.
- **Causa:** con `delegate_to`, las variables de conexion de la maquina delegada se plantillan con las del equipo original; `ansible_host` acababa con la IP de DB01.
- **Solucion:** variable `ca01_host` en `group_vars/all/pki.yml` y `vars: ansible_host: "{{ ca01_host }}"` en cada tarea delegada.

### 48. PC01 no confiaba en el certificado de APP01
- **Sintoma:** desde PC01, `Invoke-WebRequest https://app01.aomtech.lab` fallaba por el certificado.
- **Causa:** la raiz de la CA (AOMTECH-CA) llega a los equipos por directiva de grupo, y PC01 aun no la habia aplicado.
- **Solucion:** `ca01.yml` termina con un play para `dominio:equipos` que, si falta la raiz, lanza `gpupdate` y `certutil -pulse` como SYSTEM.

## Copias de seguridad (BKP01)

### 49. Veeam Backup & Replication descartado
- **Sintoma:** el instalador de Veeam 13.1.2.57 se cerraba con la excepcion 0x80131506 de .NET en todos los modos probados: con `become`, con un fichero de respuestas minimo, por WinRM normal y desde una tarea programada.
- **Decision:** se abandona Veeam y se usan herramientas del propio sistema: Copias de seguridad de Windows Server (wbadmin) para DC01, DC02, CA01 y FS01, y `pg_dump` por SSH para DB01. BKP01 es un Windows Server fuera del dominio.

### 50. Contrasena de las cuentas de copia rechazada
- **Sintoma:** `win_user` fallaba con "The password does not meet the password policy requirements", aunque `net user` aceptaba la misma contrasena.
- **Causa:** con la complejidad activada, Windows no acepta una contrasena que contenga trozos de 3 o mas caracteres del nombre completo de la cuenta (el nombre se parte por espacios, guiones, etc.). El nombre completo era "Copia DC01" y la contrasena llevaba "Copia".
- **Solucion:** nombre completo "Copia <EQUIPO>" y una contrasena sin esos trozos (`copias_password` en `credenciales.yml`).

### 51. wbadmin: "The user does not have write permission to the remote shared folder"
- **Sintoma:** las copias de los 4 Windows no empezaban (evento 19, codigo 0x80790093). Con la cuenta de la copia, desde DC02 se podia escribir y crear carpetas en su carpeta de BKP01.
- **Causa:** dos cosas. 1) wbadmin cambia los permisos de la carpeta de la copia, y con "Modificar" la cuenta no puede (`icacls` daba "Access is denied"). 2) wbadmin comprueba el permiso en la raiz del recurso compartido, no en la subcarpeta de destino; la raiz (`E:\Entrada`) era solo de administradores. Comprobado con un recurso temporal cuya raiz era la carpeta de DC02: la copia termino bien.
- **Solucion:** un recurso compartido por equipo (`\\bkp01\Copia-<EQUIPO>`) con la raiz en su carpeta y control total solo para su cuenta y Administradores (recurso y NTFS).

### 52. La clave SSH de BKP01 "demasiado abierta"
- **Sintoma:** la copia de la base de datos fallaba: `WARNING: UNPROTECTED PRIVATE KEY FILE! ... Permissions for 'C:\Copias\clave_db01' are too open`.
- **Causa:** OpenSSH para Windows solo usa una clave privada si su propietario y todos los que tienen permiso son SYSTEM, Administradores o el propio usuario. `ssh-keygen` la creo con la cuenta de Ansible (`vagrant`) de propietaria y con permiso para ella, y la tarea la usa como SYSTEM.
- **Solucion:** `copias.yml` pone a SYSTEM de propietario y deja permiso solo a SYSTEM y Administradores.

### 53. CA01: "The mounted backup volume is inaccessible"
- **Sintoma:** la copia de CA01 copiaba la particion EFI y fallaba en C: (0x807800C5). La primera vez, con las 4 copias lanzadas a la vez, con "The specified backup disk cannot be found"; despues, siempre con "The mounted backup volume is inaccessible", tambien copiando solo C:.
- **Descartado:** la memoria (minimo de 680 MB libres durante la copia), los escritores de VSS (todos bien) y la deduplicacion (DC02 copio bien encima de su copia deduplicada).
- **Causa probable:** la primera copia de CA01 quedo cortada (un VHDX de 4 MB) y las siguientes intentaban reutilizarla. Microsoft avisa de que una copia nueva en una carpeta compartida va encima de la anterior y de que, si falla, puede quedar sin copia valida.
- **Solucion:** la tarea de cada equipo ejecuta `C:\Copias\copia.ps1`, que borra la copia anterior de su recurso antes de lanzar wbadmin (BKP01 ya la ha guardado con su fecha en el almacen). La zona de entrada se excluye de la deduplicacion. Con esto, las 4 copias terminaron bien.

### 54. Comandos de prueba que fallaban por las comillas
- **Sintomas:** en bash, una `!` dentro de comillas dobles se interpreta como historial; en `win_shell` (forma libre), `'E:\Entrada\'` daba "unbalanced quotes" porque Ansible toma `\'` como comilla escapada.
- **Solucion:** las pruebas largas van en un playbook escrito con `cat > archivo <<'EOF'` y usan `win_powershell` con `script:`, que Ansible no parte.

### 55. Comprobacion de las copias
- **Resultado (`copias-comprobar.yml`):** las 4 copias de Windows terminan con resultado 0; el archivo de prueba de FS01 se recupera de la imagen guardada con el mismo hash; en las imagenes estan `ntds.dit` (DC01) y `AOMTECH-CA.edb` (CA01); la copia de la base de datos se restaura en una base de prueba con los mismos registros (lotes 40, envios 30, lecturas 4033).
- **Aviso sin efecto:** al traer la copia de la base de datos a ANS01, `fetch` avisa "Invalid Reparse Tag: 2147483667". Es la etiqueta de un archivo deduplicado (0x80000013) del almacen; la copia llega entera, como muestra la restauracion.

## Fase 2: complementos (antes fase 3)

### 56. PC02 no arrancaba: "No se pueden asignar 4096 MB de RAM" (0x800705AA)
- **Sintoma:** `vagrant up PC02` creaba la VM pero Hyper-V no la arrancaba.
- **Causa:** el host (64 GB) tenia el lab de las fases 1 y 2 encendido (42 GB) y otros programas abiertos; no quedaban 4 GB libres. Con los programas cerrados arranco.
- **Consecuencia de diseno:** con 64 GB no caben todas las piezas de la fase 3 a la vez con las fases 1 y 2. Por eso se despliegan por piezas (`desplegar.ps1 -Fase3 PCs,Web,Kali`) y se apaga lo que un lab concreto no use.

### 57. Formato de la redireccion de puertos en OPNsense 26.7
- **Duda:** desde la 26.1, la redireccion de puertos (Destination NAT) paso a otro formato y no encontre su documentacion oficial.
- **Solucion:** se uso el formato clasico (`<nat><rule>`) en la plantilla de FW01 y se comprobo en el propio filtro: `pfctl -s nat` muestra `rdr on hn6 ... port = https -> 10.10.50.10 port 443` (lo mira `web01-comprobar.yml`).

### 58. Desde KALI no se llegaba al portal
- **Sintoma:** la comprobacion desde KALI daba 000 en el portal y ningun puerto abierto, aunque FW01 tenia la redireccion cargada.
- **Causa:** ruta asimetrica. WEB01 aun tenia su tarjeta de aprovisionamiento (Default Switch) y respondia por ella, no por FW01 (`ip route get 203.0.113.66` salia por `eth0`). Al desconectarla, la prueba salio bien.
- **Solucion:** en `desplegar.ps1`, KALI se crea al final, con el despliegue ya cerrado; despues se le desconecta tambien su tarjeta de aprovisionamiento.

### 59. "another process is already executing an action on the machine"
- **Causa:** se lanzo la comprobacion de KALI antes de configurar su red y se corto con Ctrl+C; Vagrant siguio terminandola por detras y tenia la maquina bloqueada.
- **Solucion:** esperar a que termine y lanzar los provisionadores en orden (`red-externa` y despues `comprobar`).

### 60. La instalacion de Wazuh fallaba a medias en un despliegue desde cero
- **Sintoma:** el asistente de Wazuh instalo el indexador y fallo al instalar el servidor; los reintentos decian "Wazuh indexer already installed".
- **Causa:** las actualizaciones automaticas de Ubuntu (`apt-daily-upgrade`) arrancaron solas a las 09:07:35, cogieron apt (actualizaron `libslang2`) y a las 09:07:43 el asistente no pudo instalar. Es un problema conocido: bug 1711428 de cloud-init en Launchpad. La espera a que apt estuviera libre se hacia antes, y las actualizaciones arrancaron despues.
- **Solucion:** `tareas/apt-pausar.yml` para los temporizadores de las actualizaciones automaticas y espera a que terminen las que esten en marcha (`systemd-run` ordenado despues de `apt-daily` y `apt-daily-upgrade`); `tareas/apt-reanudar.yml` las vuelve a poner en marcha al final del play. Se usa en todos los playbooks que instalan paquetes en Ubuntu. Si una instalacion de Wazuh queda a medias, el siguiente intento usa `-o`, como indica el propio asistente.

## Optimizacion del despliegue

### 61. Las RSAT de ADM01 se llevaban 35 minutos de cada despliegue
- **Causa:** en Windows 11 son caracteristicas a peticion y se descargan de Windows Update en cada despliegue.
- **Solucion:** plantilla propia `aom/windows-11-adm` (fuente `adm` en `packer/windows-11`) con las RSAT instaladas como SYSTEM antes del sysprep. `adm01.yml` solo comprueba que estan. Fabricar la plantilla tarda unos 37 minutos, una sola vez.
- **Resultado:** el despliegue desde cero con `-Fase3 Web,Kali` paso de 105 a 69 minutos, con todos los playbooks a la primera. `desplegar.ps1` muestra ahora cuanto tarda cada paso.

### 62. Mensaje de commit incompleto
- El commit `16514a8` ("Fase 3: PC02 y PC03, y piezas opcionales con -Fase3") incluye tambien todo lo de WEB01, porque el zip de WEB01 se descomprimio antes de hacerlo. El codigo es correcto; solo el mensaje se queda corto.

## Tres fases

### 63. DC02 promocionado con su nombre aleatorio (WIN-...)
- **Sintoma:** en el despliegue de la fase 1, `dhcp.yml` falla tres veces al crear la conmutacion por error: "Failed to verify if a failover relationship by the name DC01-DC02 exists on server dc02.aomtech.lab" (WIN32 1722).
- **Comprobacion:** `Resolve-DnsName dc02.aomtech.lab` no existe ni en el DNS de DC01 ni en el de DC02. `repadmin /replsummary` en DC01 muestra como origen de la replicacion `WIN-493I4J11C9V`: DC02 se promociono con el nombre que Windows pone al instalarse.
- **Causa:** Vagrant pone el nombre al crear la VM ("Setting hostname...") y reinicia, pero esa vez Windows dejo el cambio pendiente y la promocion se hizo con el nombre antiguo. Es intermitente: en los despliegues anteriores no habia pasado. `ad-dominio.yml` daba el nombre por bueno sin comprobarlo.
- **Solucion:** en `ad-dominio.yml`, antes de crear el bosque (DC01) y antes de promocionar (DC02), `win_hostname` con el nombre del inventario y reinicio si hace falta. Solo mientras el equipo no es DC: un DC ya promocionado no se renombra.

### 64. KALI no arranca por falta de memoria del anfitrion
- **Sintoma:** en el despliegue completo (fases 1, 2 y 3 con WEB01 y KALI), todo termina bien hasta el ultimo paso: `vagrant up KALI` falla con "El sistema no tiene memoria suficiente para iniciar la maquina virtual KALI con 3072 megabytes de RAM" (0x8007000E).
- **Causa:** no es del lab. Las maquinas encendidas suman 44 GB antes de KALI y KALI pide 3 mas; con 64 GB en el anfitrion, Windows y Firefox (unos 5 GB) dejaron menos de 3 GB libres. Las maquinas de Hyper-V reservan su RAM fija al arrancar, asi que no hay margen.
- **Comprobacion:** `(Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory` con el lab borrado: 52,7 GB libres. `Get-Process` ordenado por memoria: Firefox, unos 5 GB entre todos sus procesos.
- **Solucion:** cerrar el navegador durante el despliegue y repetirlo desde cero: 65 minutos, sin fallos. En el README queda como requisito: con 64 GB, el lab completo necesita el anfitrion casi libre.

