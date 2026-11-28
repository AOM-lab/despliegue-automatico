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
