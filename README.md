# Despliegue automatizado de infraestructura híbrida corporativa

Laboratorio que despliega desde cero la infraestructura de una empresa ficticia de 80 empleados, AOM-Technologies, en Hyper-V, con Packer, Vagrant y Ansible: de nada a una empresa funcionando y comprobada, con un solo comando.

La explicación completa (diseño, red, funcionamiento, instalación y pruebas) está en la entrada del lab: [aom-sec.com](https://aom-sec.com/labs/despliegue_automatizado/despliegue_automatizado_infraestructura_hibrida).

## Qué se despliega

**Fase 1, estructura (12 máquinas, 42 GB de RAM)**

| Máquina | Sistema | Función |
|---|---|---|
| FW01 | OPNsense 26.7 | Firewall y router entre las 6 redes |
| DC01, DC02 | Windows Server 2022 | Dominio `aomtech.lab`, DNS y DHCP |
| CA01 | Windows Server 2022 | Autoridad de certificación |
| FS01 | Windows Server 2022 | Ficheros por departamento |
| DB01 | Ubuntu 24.04 | PostgreSQL 16 |
| APP01 | Ubuntu 24.04 | Plataforma de trazabilidad (Flask + Nginx) |
| BKP01 | Windows Server 2022 | Copias de seguridad, fuera del dominio |
| ADM01 | Windows 11 Enterprise | Equipo de administración |
| MON01 | Ubuntu 24.04 | Wazuh |
| ANS01 | Ubuntu 24.04 | Ansible |
| PC01 | Windows 11 Enterprise | Puesto de trabajo |

**Fase 2, complementos opcionales:** PC02 y PC03 (8 GB), WEB01 con el portal de clientes en la DMZ (2 GB) y KALI en la red externa (3 GB).

## Requisitos

- Windows 11 Pro o Enterprise con Hyper-V.
- 64 GB de RAM, que es con lo que está probado.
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
| 1 | Desplegar la fase 1 |
| 2 | Desplegar la fase 1 y los complementos que elijas |
| 3 / 4 | Arrancar / apagar el lab en orden |
| 5 | Estado, RAM y disco de cada máquina, y comprobación del lab |
| 6 | Eliminar las máquinas (o también plantillas y redes) |

Desde cero, la fase 1 con WEB01 y KALI tardó 69 minutos.

## Estructura

```
lab.ps1          menú
desplegar.ps1    despliegue completo
Vagrantfile      máquinas del lab
packer\          recetas de las plantillas
hyperv\          scripts de Hyper-V (redes, FW01, arranque, cierre)
ansible\         playbooks y datos del lab
kali\            scripts de KALI
docs\            registro de problemas
```

## Aviso

Es un laboratorio. Las contraseñas del repositorio son públicas a propósito y solo valen para el lab: no las reutilices en ningún otro sitio. Las ISO de Windows son versiones de evaluación (Windows Server 2022, 180 días; Windows 11 Enterprise, 90 días).
