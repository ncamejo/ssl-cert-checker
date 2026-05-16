# 🔐 ssl-cert-checker

Script de Bash para validar automáticamente si un certificado SSL coincide con su llave privada, generar un reporte técnico de hashes y producir una plantilla de correo lista para enviar a soporte en caso de incompatibilidad.

---

## 📋 ¿Qué hace?

- Detecta automáticamente la llave privada y los certificados en el directorio actual y subcarpetas
- Compara los módulos MD5 de cada certificado contra la llave privada
- Muestra claramente cuáles certificados coinciden ✅ y cuáles no ❌
- Genera un reporte de hashes con los comandos exactos utilizados
- Produce una plantilla de correo lista para enviar a la CA solicitando reemisión

---

## 🚀 Uso

    # Clonar el repositorio
    git clone https://github.com/tu-usuario/ssl-cert-checker.git

    # Copiar el script a la carpeta donde están tus certificados
    cp ssl-cert-checker/ssl-cert-checker.sh /ruta/a/tus/certificados/

    # Entrar a la carpeta
    cd /ruta/a/tus/certificados/

    # Dar permisos de ejecución y correr
    chmod +x ssl-cert-checker.sh
    ./ssl-cert-checker.sh

---

## 📁 Estructura esperada de archivos

El script busca automáticamente en el directorio actual y subcarpetas. Ejemplo de estructura compatible:

    📁 mis-certificados/
    ├── dominio.com-PrivateKey.pem
    ├── dominio.com-CSR.pem
    ├── ssl-cert-checker.sh
    └── 📁 dominio.com-certificates/
        ├── dominio.com-certificate.crt
        ├── dominio.com-certificate.pem
        ├── dominio.com-intermediate.pem
        └── dominio.com-root.pem

---

## ✅ Ejemplo de salida — Par válido

    🔍 Escaneando directorio actual y subcarpetas...
    --------------------------------------------------
    🔑 Llave detectada: dominio.com-PrivateKey.pem
       Hash: MD5(stdin)= 9b16f72522a4337bb80e51313a83f5ab
    --------------------------------------------------
    ✅ ¡MATCH PERFECTO! -> dominio.com-certificates/dominio.com-certificate.crt
    --------------------------------------------------
    🎉 Tienes un par válido listo para instalar en Nginx.

---

## ❌ Ejemplo de salida — Certificado incompatible

    🔍 Escaneando directorio actual y subcarpetas...
    --------------------------------------------------
    🔑 Llave detectada: dominio.com-PrivateKey.pem
       Hash: MD5(stdin)= 9b16f72522a4337bb80e51313a83f5ab
    --------------------------------------------------
    ❌ No coincide -> dominio.com-certificates/dominio.com-certificate.crt
    --------------------------------------------------
    ⚠️  Ningún certificado coincide con la llave privada.

    📸 --- REPORTE DE HASHES PARA SOPORTE TÉCNICO --- 📸
    Llave Privada (dominio.com-PrivateKey.pem):
       MD5(stdin)= 9b16f72522a4337bb80e51313a83f5ab

    Certificados incompatibles entregados:
    dominio.com-certificates/dominio.com-certificate.crt:
       MD5(stdin)= cfd2d504568e54bc91a3392a19dc9dda

    Comandos utilizados para la validación:
      openssl rsa  -noout -modulus -in "dominio.com-PrivateKey.pem" | openssl md5
      openssl x509 -noout -modulus -in "dominio.com-certificate.crt" | openssl md5
    --------------------------------------------------

    📝 --- PLANTILLA DE CORREO LISTA PARA COPIAR --- 📝

    Asunto: URGENTE: Error de origen SSL (Key Values Mismatch) - Reemisión requerida

    Saludos equipo,

    Les escribo para notificar que el paquete SSL entregado presenta un error de origen.
    Tras realizar la validación criptográfica de los módulos (ver captura de pantalla adjunta),
    confirmamos que el Certificado entregado NO coincide con nuestra Llave Privada.

    Como pueden observar, las firmas son distintas. El certificado entregado
    pertenece a una solicitud/CSR distinta. Por favor, NO reenvíen este mismo
    paquete. Necesitamos una REEMISIÓN (Reissue) desde cero. Adjuntamos nuestro
    CSR original para que lo usen como base.

    Quedo atento a la entrega del nuevo certificado corregido.
    --------------------------------------------------

---

## 🔧 Requisitos

- Bash 4+
- `openssl` instalado (`sudo apt install openssl` en Debian/Ubuntu)

---

## 📌 Casos de uso

- Verificar paquetes SSL entregados por una CA antes de instalarlos en el servidor
- Diagnosticar errores de Nginx: `SSL_CTX_use_PrivateKey() failed — key values mismatch`
- Generar evidencia técnica para solicitar reemisión de certificados a soporte

---

## 📄 Licencia

MIT