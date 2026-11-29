# Sysprep con /quit (no apaga) y espera a que Windows marque la imagen como
# generalizada. Despues programa el apagado de la propia VM (Packer no puede
# enviar ordenes por WinRM tras el sysprep). El apagado va con 60 s de margen:
# Packer tiene que recibir el final del script antes de que la VM se apague;
# si no, reintenta y falla. Si sysprep termina sin generalizar, se muestra
# setuperr.log y el build falla en el momento.
& "$env:SystemRoot\System32\Sysprep\Sysprep.exe" /generalize /oobe /quiet /quit /mode:vm /unattend:C:\Windows\Temp\unattend.xml
Start-Sleep -Seconds 10
$clave  = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Setup\State'
$limite = (Get-Date).AddMinutes(30)
while ($true) {
    $estado = (Get-ItemProperty $clave).ImageState
    if ($estado -eq 'IMAGE_STATE_GENERALIZE_RESEAL_TO_OOBE') {
        Write-Output "Sysprep terminado: $estado. La VM se apaga en 60 s."
        shutdown /s /t 60 /f /d p:4:1 /c "Packer: fin de sysprep"
        break
    }
    $vivo = Get-Process -Name sysprep -ErrorAction SilentlyContinue
    if (-not $vivo -or (Get-Date) -gt $limite) {
        Start-Sleep -Seconds 5
        $estado = (Get-ItemProperty $clave).ImageState
        if ($estado -eq 'IMAGE_STATE_GENERALIZE_RESEAL_TO_OOBE') { continue }
        Write-Output "Sysprep no generalizo la imagen. Estado: $estado"
        Get-Content "$env:SystemRoot\System32\Sysprep\Panther\setuperr.log" -ErrorAction SilentlyContinue
        exit 1
    }
    Write-Output "Esperando a sysprep... ($estado)"
    Start-Sleep -Seconds 10
}
