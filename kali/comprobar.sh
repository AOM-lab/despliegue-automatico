#!/bin/bash
# KALI (complemento de la fase 3): que ve un atacante desde internet. Solo lee.
#   vagrant provision KALI --provision-with comprobar
# Argumentos: IP de FW01 en la Externa, nombre del portal y puertos que deben
# estar abiertos (los publicados), separados por espacios.
FW="$1"; PORTAL="$2"; ESPERADOS="$3"
fallos=0

portal=$(curl -sk -o /dev/null -w '%{http_code}' "https://$PORTAL/consulta")
entrar=$(curl -sk -o /dev/null -w '%{http_code}' "https://$PORTAL/entrar")
echo "Portal (/consulta): $portal"
echo "Inicio de sesion de la plataforma (/entrar): $entrar"
[ "$portal" = 200 ] || fallos=1
[ "$entrar" = 404 ] || fallos=1

emisor=$(echo | openssl s_client -connect "$FW:443" -servername "$PORTAL" 2>/dev/null | openssl x509 -noout -issuer 2>/dev/null)
echo "Certificado del portal: $emisor"

abiertos=""
for p in 21 22 23 25 53 80 88 110 135 139 143 389 443 445 465 587 636 993 995 1514 1515 3306 3389 5432 5985 5986 8000 8080 8443; do
    timeout 2 bash -c "</dev/tcp/$FW/$p" 2>/dev/null && abiertos="$abiertos $p"
done
abiertos="${abiertos# }"
echo "Puertos abiertos en $FW: ${abiertos:-ninguno} (deben ser: $ESPERADOS)"
[ "$abiertos" = "$ESPERADOS" ] || fallos=1

[ $fallos = 0 ] && echo "RESULTADO: OK" || { echo "RESULTADO: FALLA"; exit 1; }
