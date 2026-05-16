#!/bin/bash
# Script para validar pares SSL y generar reporte/plantilla de soporte

echo "🔍 Escaneando directorio actual y subcarpetas..."
echo "--------------------------------------------------"

SCRIPT_NAME=$(basename "$0")

# 1. Encontrar la llave privada
KEY_FILE=$(grep -RIl "PRIVATE KEY" . 2>/dev/null | grep -v "$SCRIPT_NAME" | head -n 1)

if [ -z "$KEY_FILE" ]; then
    echo "❌ No se encontró ninguna Llave Privada."
    exit 1
fi

KEY_FILE_CLEAN=${KEY_FILE#./}
echo "🔑 Llave detectada: $KEY_FILE_CLEAN"
KEY_HASH=$(openssl rsa -noout -modulus -in "$KEY_FILE" 2>/dev/null | openssl md5)
echo "   Hash: $KEY_HASH"
echo "--------------------------------------------------"

# 2. Encontrar certificados (excluir CSRs por contenido, no por nombre)
CERT_FILES=$(grep -RIl "BEGIN CERTIFICATE" . 2>/dev/null | while read -r f; do
    grep -q "CERTIFICATE REQUEST" "$f" 2>/dev/null && continue
    echo "$f"
done | grep -v "$KEY_FILE" | grep -v "$SCRIPT_NAME")

if [ -z "$CERT_FILES" ]; then
    echo "❌ No se encontraron Certificados para comparar."
    exit 1
fi

MATCH_FOUND=0
REPORT_CERTS=""
MAIN_CERT_CLEAN=""
MAIN_CERT_HASH=""

# 3. Comparar certificados
while read -r CERT; do
    [ -z "$CERT" ] && continue

    CERT_CLEAN=${CERT#./}
    CERT_HASH=$(openssl x509 -noout -modulus -in "$CERT" 2>/dev/null | openssl md5)

    if [ -z "$CERT_HASH" ] || [[ "$CERT_HASH" == *"error"* ]]; then
        continue
    fi

    if [ "$KEY_HASH" == "$CERT_HASH" ]; then
        echo "✅ ¡MATCH PERFECTO! -> $CERT_CLEAN"
        MATCH_FOUND=1
    else
        echo "❌ No coincide      -> $CERT_CLEAN"
        REPORT_CERTS+="$CERT_CLEAN:\n   $CERT_HASH\n\n"
        if [ -z "$MAIN_CERT_CLEAN" ] || [[ "$CERT_CLEAN" == *".crt"* ]]; then
            MAIN_CERT_CLEAN="$CERT_CLEAN"
            MAIN_CERT_HASH="$CERT_HASH"
        fi
    fi
done <<< "$CERT_FILES"

echo "--------------------------------------------------"

if [ $MATCH_FOUND -eq 1 ]; then
    echo "🎉 Tienes un par válido listo para instalar en tu servidor web."
else
    echo "⚠️  Ningún certificado coincide con la llave privada."
    echo ""
    echo "📸 --- REPORTE DE HASHES PARA SOPORTE TÉCNICO --- 📸"
    echo "Llave Privada ($KEY_FILE_CLEAN):"
    echo -e "\033[1;32m   $KEY_HASH\033[0m"
    echo ""
    echo "Certificados incompatibles entregados:"
    echo -e "\033[1;31m$REPORT_CERTS\033[0m"
    echo "Comandos utilizados para la validación:"
    echo "  openssl rsa  -noout -modulus -in \"$KEY_FILE_CLEAN\" | openssl md5"
    echo "  openssl x509 -noout -modulus -in \"$MAIN_CERT_CLEAN\" | openssl md5"
    echo "--------------------------------------------------"
    echo ""
    echo "📝 --- PLANTILLA DE CORREO LISTA PARA COPIAR --- 📝"
    echo ""
    echo "Asunto: URGENTE: Error de origen SSL (Key Values Mismatch) - Reemisión requerida"
    echo ""
    echo "Saludos equipo,"
    echo ""
    echo "Les escribo para notificar que el paquete SSL entregado presenta un error de origen."
    echo "Tras realizar la validación criptográfica de los módulos (ver captura de pantalla adjunta),"
    echo "confirmamos que el Certificado entregado NO coincide con nuestra Llave Privada."
    echo ""
    echo "Detalle de la validación (Módulos MD5):"
    echo "- Llave Privada: $KEY_FILE_CLEAN"
    echo "  Hash: $KEY_HASH"
    echo ""
    echo "- Certificado: $MAIN_CERT_CLEAN"
    echo "  Hash: $MAIN_CERT_HASH"
    echo ""
    echo "Comandos utilizados:"
    echo "  openssl rsa  -noout -modulus -in \"$KEY_FILE_CLEAN\" | openssl md5"
    echo "  openssl x509 -noout -modulus -in \"$MAIN_CERT_CLEAN\" | openssl md5"
    echo ""
    echo "Como pueden observar, las firmas son distintas. El certificado entregado"
    echo "pertenece a una solicitud/CSR distinta. Por favor, NO reenvíen este mismo"
    echo "paquete. Necesitamos una REEMISIÓN (Reissue) desde cero. Adjuntamos nuestro"
    echo "CSR original para que lo usen como base."
    echo ""
    echo "Quedo atento a la entrega del nuevo certificado corregido."
    echo "--------------------------------------------------"
fi
