# Generaliza la instalacion (SID unico por copia) y la deja lista para el OOBE.
# Se lanza con /quit y se espera aqui a que termine. Lanzado como shutdown_command
# por WinRM, Windows lo corto a mitad: setupact.log se detenia en
# "Sysprep Generalize Drivers", sin errores, y la VM no se apagaba.
# Metodo basado en el ejemplo de la documentacion de Packer (builder azure-arm).

& "$env:SystemRoot\System32\Sysprep\Sysprep.exe" /generalize /oobe /quiet /quit /mode:vm /unattend:C:\Windows\Temp\unattend.xml

$limite = (Get-Date).AddMinutes(30)
while ($true) {
    $estado = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Setup\State').ImageState
    if ($estado -eq 'IMAGE_STATE_GENERALIZE_RESEAL_TO_OOBE') {
        Write-Output "Sysprep terminado: $estado. Apagando."
        # Apagado desde esta misma sesion: tras el sysprep, Packer no puede
        # abrir otra por WinRM (disable_shutdown en la plantilla)
        shutdown /s /t 10 /f /d p:4:1 /c "Packer: fin de sysprep"
        break
    }
    if ((Get-Date) -gt $limite) {
        Write-Output "Sysprep no termino en 30 minutos. Estado: $estado"
        Get-Content "$env:SystemRoot\System32\Sysprep\Panther\setuperr.log" -ErrorAction SilentlyContinue
        exit 1
    }
    Write-Output "Esperando a sysprep... ($estado)"
    Start-Sleep -Seconds 10
}
