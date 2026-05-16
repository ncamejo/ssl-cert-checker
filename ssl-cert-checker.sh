#!/bin/bash
# Script para validar pares SSL y generar reporte/plantilla de soporte
# v2.0 — Robustez mejorada: multi-llave, fixed-string grep, validación de dependencias

set -euo pipefail

# ─── Colores ────────────────────────────────────────────────────────────────
GREEN='\033[1;32m'
RED='\033[1;31m'
RESET='\033[0m'

# ─── Uso / flags ────────────────────────────────────────────────────────────
OUTPUT_FILE=""
SCRIPT_NAME=$(basename "$0")

usage() {
    echo "Uso: $SCRIPT_NAME [-o archivo_salida]"
    echo ""
    echo "  -o <archivo>   Guarda el reporte también en un archivo de texto"
    echo "  -h             Muestra esta ayuda"
    exit 0
}

while getopts ":o:h" opt; do
    case $opt in
        o) OUTPUT_FILE="$OPTARG" ;;
        h) usage ;;
        :) echo "❌ La opción -$OPTARG requiere un argumento."; exit 1 ;;
        \?) echo "❌ Opción desconocida: -$OPTARG"; exit 1 ;;
    esac
done

# ─── Función de salida (pantalla + archivo opcional) ─────────────────────────
log() {
    echo -e "$@"
    if [ -n "$OUTPUT_FILE" ]; then
        # Strip códigos ANSI al escribir al archivo
        echo -e "$@" | sed 's/\x1b\[[0-9;]*m//g' >> "$OUTPUT_FILE"
    fi
}

# Inicializar archivo de salida limpio
if [ -n "$OUTPUT_FILE" ]; then
    > "$OUTPUT_FILE"
fi

# ─── Verificar dependencias ──────────────────────────────────────────────────
if ! command -v openssl &>/dev/null; then
    echo "❌ 'openssl' no está instalado o no está en el PATH."
    echo "   En Debian/Ubuntu: sudo apt install openssl"
    exit 1
fi

# ─── Escaneo ────────────────────────────────────────────────────────────────
log "🔍 Escaneando directorio actual y subcarpetas..."
log "--------------------------------------------------"

# 1. Encontrar TODAS las llaves privadas (no solo la primera)
mapfile -t KEY_FILES < <(grep -RIlF "PRIVATE KEY" . 2>/dev/null | grep -vF "$SCRIPT_NAME" | sort)

if [ ${#KEY_FILES[@]} -eq 0 ]; then
    log "❌ No se encontró ninguna Llave Privada."
    exit 1
fi

if [ ${#KEY_FILES[@]} -gt 1 ]; then
    log "⚠️  Se encontraron múltiples llaves privadas. Se usará la primera:"
    for k in "${KEY_FILES[@]}"; do
        log "   • ${k#./}"
    done
    log ""
fi

KEY_FILE="${KEY_FILES[0]}"
KEY_FILE_CLEAN="${KEY_FILE#./}"
log "🔑 Llave detectada: $KEY_FILE_CLEAN"

KEY_HASH=$(openssl rsa -noout -modulus -in "$KEY_FILE" 2>/dev/null | openssl md5)
if [ -z "$KEY_HASH" ]; then
    log "❌ No se pudo calcular el hash de la llave privada. ¿Está encriptada?"
    exit 1
fi
log "   Hash: $KEY_HASH"
log "--------------------------------------------------"

# 2. Encontrar certificados (excluir CSRs por contenido, no por nombre)
mapfile -t CERT_FILES < <(
    grep -RIlF "BEGIN CERTIFICATE" . 2>/dev/null | while IFS= read -r f; do
        grep -qF "CERTIFICATE REQUEST" "$f" 2>/dev/null && continue
        echo "$f"
    done | grep -vF "$KEY_FILE" | grep -vF "$SCRIPT_NAME" | sort
)

if [ ${#CERT_FILES[@]} -eq 0 ]; then
    log "❌ No se encontraron Certificados para comparar."
    exit 1
fi

MATCH_FOUND=0
REPORT_CERTS=""
MAIN_CERT_CLEAN=""
MAIN_CERT_HASH=""

# 3. Comparar cada certificado contra la llave
for CERT in "${CERT_FILES[@]}"; do
    [ -z "$CERT" ] && continue

    CERT_CLEAN="${CERT#./}"
    CERT_HASH=$(openssl x509 -noout -modulus -in "$CERT" 2>/dev/null | openssl md5)

    if [ -z "$CERT_HASH" ] || [[ "$CERT_HASH" == *"error"* ]]; then
        log "⚠️  No se pudo leer: $CERT_CLEAN (se omite)"
        continue
    fi

    if [ "$KEY_HASH" = "$CERT_HASH" ]; then
        log "✅ ¡MATCH PERFECTO! -> $CERT_CLEAN"
        MATCH_FOUND=1
    else
        log "❌ No coincide      -> $CERT_CLEAN"
        REPORT_CERTS+="$CERT_CLEAN:\n   $CERT_HASH\n\n"
        # Priorizar .crt como certificado principal para el reporte
        if [ -z "$MAIN_CERT_CLEAN" ] || [[ "$CERT_CLEAN" == *".crt"* ]]; then
            MAIN_CERT_CLEAN="$CERT_CLEAN"
            MAIN_CERT_HASH="$CERT_HASH"
        fi
    fi
done

log "--------------------------------------------------"

# ─── Resultado ───────────────────────────────────────────────────────────────
if [ $MATCH_FOUND -eq 1 ]; then
    log "🎉 Tienes un par válido listo para instalar en tu servidor web."
else
    log "⚠️  Ningún certificado coincide con la llave privada."
    log ""
    log "📸 --- REPORTE DE HASHES PARA SOPORTE TÉCNICO --- 📸"
    log "Llave Privada ($KEY_FILE_CLEAN):"
    log "${GREEN}   $KEY_HASH${RESET}"
    log ""
    log "Certificados incompatibles entregados:"
    log "${RED}${REPORT_CERTS}${RESET}"
    log "Comandos utilizados para la validación:"
    log "  openssl rsa  -noout -modulus -in \"$KEY_FILE_CLEAN\" | openssl md5"
    log "  openssl x509 -noout -modulus -in \"$MAIN_CERT_CLEAN\" | openssl md5"
    log "--------------------------------------------------"
    log ""
    log "📝 --- PLANTILLA DE CORREO LISTA PARA COPIAR --- 📝"
    log ""
    log "Asunto: URGENTE: Error de origen SSL (Key Values Mismatch) - Reemisión requerida"
    log ""
    log "Saludos equipo,"
    log ""
    log "Les escribo para notificar que el paquete SSL entregado presenta un error de origen."
    log "Tras realizar la validación criptográfica de los módulos (ver captura de pantalla adjunta),"
    log "confirmamos que el Certificado entregado NO coincide con nuestra Llave Privada."
    log ""
    log "Detalle de la validación (Módulos MD5):"
    log "- Llave Privada: $KEY_FILE_CLEAN"
    log "  Hash: $KEY_HASH"
    log ""
    log "- Certificado: $MAIN_CERT_CLEAN"
    log "  Hash: $MAIN_CERT_HASH"
    log ""
    log "Comandos utilizados:"
    log "  openssl rsa  -noout -modulus -in \"$KEY_FILE_CLEAN\" | openssl md5"
    log "  openssl x509 -noout -modulus -in \"$MAIN_CERT_CLEAN\" | openssl md5"
    log ""
    log "Como pueden observar, las firmas son distintas. El certificado entregado"
    log "pertenece a una solicitud/CSR distinta. Por favor, NO reenvíen este mismo"
    log "paquete. Necesitamos una REEMISIÓN (Reissue) desde cero. Adjuntamos nuestro"
    log "CSR original para que lo usen como base."
    log ""
    log "Quedo atento a la entrega del nuevo certificado corregido."
    log "--------------------------------------------------"

    if [ -n "$OUTPUT_FILE" ]; then
        log ""
        log "💾 Reporte guardado en: $OUTPUT_FILE"
    fi
fi