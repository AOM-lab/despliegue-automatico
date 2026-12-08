# Despliegue automatizado de infraestructura corporativa

Laboratorio que despliega desde cero la infraestructura de una empresa ficticia de 80 empleados, AOM-Technologies, en Hyper-V, con Packer, Vagrant y Ansible: de nada a una empresa funcionando y comprobada, con un solo comando.

La explicación completa (diseño, red, funcionamiento, instalación y pruebas) está en la entrada del lab: [aom-sec.com](https://aom-sec.com/labs/despliegue_automatizado/despliegue_automatizado_infraestructura_corporativa).

## Qué se despliega

El lab va en tres fases y cada una incluye las anteriores: primero la empresa existe, después trabaja y, por último, se expone.

**Fase 1, núcleo: la empresa existe (7 máquinas, 27 GB de RAM)**

| Máquina | Sistema | Función | RAM |
|---|---|---|---|
| FW01 | OPNsense 26.7 | Firewall y router entre las 6 redes | 3 GB |
| DC01, DC02 | Windows Server 2022 | Dominio `aomtech.lab`, DNS y DHCP | 4 + 3 GB |
| ADM01 | Windows 11 Enterprise | Equipo de administración | 4 GB |
| PC01 | Windows 11 Enterprise | Puesto de trabajo | 4 GB |
| MON01 | Ubuntu 24.04 | Wazuh | 8 GB |
| ANS01 | Ubuntu 24.04 | Ansible | 1 GB |

**Fase 2, servicios: la empresa trabaja (5 máquinas más, 42 GB en total)**

| Máquina | Sistema | Función | RAM |
|---|---|---|---|
| CA01 | Windows Server 2022 | Autoridad de certificación | 2 GB |
| FS01 | Windows Server 2022 | Ficheros por departamento | 3 GB |
| DB01 | Ubuntu 24.04 | PostgreSQL 16 | 4 GB |
| APP01 | Ubuntu 24.04 | Plataforma de trazabilidad (Flask + Nginx) | 2 GB |
| BKP01 | Windows Server 2022 | Copias de seguridad, fuera del dominio | 4 GB |

**Fase 3, complementos opcionales: la empresa se expone.** PC02 y PC03 (8 GB), WEB01 con el portal de clientes en la DMZ (2 GB) y KALI en la red externa (3 GB). Necesita la fase 2: WEB01 publica la plataforma de APP01.

Las reglas de FW01 siguen a las fases: en la fase 1 no hay ninguna regla abierta hacia servidores que aún no existen.

## Requisitos

- Windows 11 Pro o Enterprise con Hyper-V.
- RAM: 27 GB para las máquinas de la fase 1, 42 GB con la fase 2 y 47 GB con WEB01 y KALI, más lo que use el propio Windows. Probado con 64 GB: con el lab completo hay que cerrar el navegador mientras se despliega (registro de problemas, punto 64), y KALI no cabe a la vez que PC02 y PC03.
- SSD con unos 600 GB libres.
- Packer, Vagrant, Git y las Deployment Tools del Windows ADK (`oscdimg` en el PATH).
- Las ISO oficiales en la carpeta `Isos\` (nombres y SHA256 en la entrada del lab).

## Uso

1. Fabricar las plantillas con Packer (`packer\`) y registrarlas con `vagrant box add` (pasos en la entrada del lab).
2. PowerShell como administrador, en la carpeta del proyecto:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\lab.ps1
```

| Opción | Qué hace |
|---|---|
| 1 | Desplegar la fase 1 (núcleo) |
| 2 | Desplegar las fases 1 y 2 (servicios) |
| 3 | Desplegar las fases 1 y 2 y los complementos que elijas (fase 3) |
| 4 / 5 | Arrancar / apagar el lab en orden |
| 6 | Estado, fase, RAM y disco de cada máquina, y comprobación del lab |
| 7 | Eliminar las máquinas (o también plantillas y redes) |

Sin el menú: `.\desplegar.ps1 -Fase 1`, `.\desplegar.ps1 -Fase 2` o `.\desplegar.ps1 -Complementos PCs,Web,Kali`.

Un lab ya desplegado se puede ampliar sin borrarlo: con la fase 1 desplegada, la opción 2 añade la fase 2, y con la fase 2, la opción 3 añade los complementos.

Tiempos medidos el 8 de diciembre de 2026, sin ningún reintento:

| Despliegue | Tiempo |
|---|---|
| Fase 1 desde cero | 43 minutos |
| Fases 1, 2 y 3 (WEB01 y KALI) desde cero | 65 minutos |
| Ampliar de la fase 1 a la 2 | 35 minutos |
| Ampliar de la fase 2 a la 3 (WEB01 y KALI) | 28 minutos |

Cada ampliación vuelve a repasar lo que ya existe antes de añadir lo nuevo, por eso sus tiempos no se suman.

## Estructura

```
lab.ps1          menú
desplegar.ps1    despliegue por fases
Vagrantfile      máquinas del lab
packer\          recetas de las plantillas
hyperv\          scripts de Hyper-V (redes, FW01, arranque, cierre)
ansible\         playbooks y datos del lab
kali\            scripts de KALI
docs\            registro de problemas
```

## Aviso

Es un laboratorio. Las contraseñas del repositorio son públicas a propósito y solo valen para el lab: no las reutilices en ningún otro sitio. Las ISO de Windows son versiones de evaluación (Windows Server 2022, 180 días; Windows 11 Enterprise, 90 días).
