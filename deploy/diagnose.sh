#!/usr/bin/env bash
# TEMPEST Store · why does /admin stay blank?
# Check the Blazor script and SignalR/WebSocket directly against the container and through the public URL.
#
# Usage (on the VPS): bash deploy/diagnose.sh https://tienda.tudominio.com
# Settings:           LOCAL_PORT=5001 (TEMPEST_HTTP_PORT)
set -uo pipefail

PUBLIC_URL="${1:?Usage: bash deploy/diagnose.sh https://tienda.tudominio.com}"
PUBLIC_URL="${PUBLIC_URL%/}"
LOCAL_URL="http://127.0.0.1:${LOCAL_PORT:-5001}"

ok() { printf '  [OK]    %s\n' "$1"; }
bad() { printf '  [FALLA] %s\n' "$1"; }

# Exit code: 0 all good · 1 /healthz · 2 negotiate · 3 WebSocket upgrade · 4 Blazor script.
check() {
    local label="$1" base="$2" code page asset asset_response negotiate token transports ws
    echo
    echo "== $label: $base"

    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$base/healthz")
    if [ "$code" != "200" ]; then
        bad "/healthz devolvió '$code' (se esperaba 200)"
        return 1
    fi
    ok "/healthz responde 200"

    # Use the actual script URL from the rendered page, including its fingerprint.
    page=$(curl -fsS --max-time 10 "$base/")
    asset=$(printf '%s\n' "$page" |
        sed -nE 's@.*<script src="(/?_framework/blazor\.web(\.[^"/]+)?\.js)".*@\1@p')
    if [ -z "$asset" ]; then
        bad "La portada no referencia el script blazor.web.js"
        return 4
    fi
    asset_response=$(curl -sS -o /dev/null -w '%{http_code} %{content_type}' --max-time 10 "$base/${asset#/}")
    case "$asset_response" in
        '200 text/javascript'*|'200 application/javascript'*) ok "$asset responde con JavaScript" ;;
        *)
            bad "$asset devolvió '$asset_response' (se esperaba 200 con JavaScript)"
            return 4
            ;;
    esac

    negotiate=$(curl -s --max-time 10 -X POST -H 'Content-Length: 0' "$base/_blazor/negotiate?negotiateVersion=1")
    token=$(printf '%s' "$negotiate" | sed -n 's/.*"connectionToken":"\([^"]*\)".*/\1/p')
    if [ -z "$token" ]; then
        bad "POST /_blazor/negotiate no devolvió connectionToken. Respuesta: ${negotiate:0:160}"
        return 2
    fi
    transports=$(printf '%s' "$negotiate" | grep -o '"transport":"[A-Za-z]*"' | cut -d'"' -f4 | tr '\n' ' ')
    ok "/_blazor/negotiate (transportes: ${transports:-?})"

    ws=$(curl -s -i --http1.1 --max-time 5 \
        -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
        -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' \
        "$base/_blazor?id=$token" 2>/dev/null | head -n 1 | tr -d '\r')
    case "$ws" in
        *" 101"*) ok "WebSocket abierto (101 Switching Protocols)" ;;
        *)
            bad "El WebSocket no se abrió: '${ws:-sin respuesta}' (se esperaba 101)"
            return 3
            ;;
    esac
}

echo "Contenedor:"
if command -v docker >/dev/null 2>&1; then
    docker ps --filter name=tempest-store --format '  {{.Names}}  {{.Status}}  {{.Ports}}' 2>/dev/null | grep . ||
        echo "  (no hay un contenedor tempest-store en ejecución o falta sudo)"
fi

check "Directo al contenedor" "$LOCAL_URL"
local_ok=$?
check "A través del dominio público" "$PUBLIC_URL"
public_ok=$?

echo
echo "== Diagnóstico"
if [ "$local_ok" -eq 4 ]; then
    echo "  Revisa el build web. El .csproj debe incluir RequiresAspNetWebAssets=true."
    echo "  Con el código actualizado, reconstruye con: docker compose up -d --build web"
elif [ "$local_ok" -ne 0 ]; then
    echo "  La app no responde bien dentro del servidor (¿puerto distinto? usa LOCAL_PORT=...)."
    echo "  Revisa: docker compose ps   y   docker compose logs --tail 100 web"
else
    case $public_ok in
        0)
            echo "  El script y el transporte responden. Si /admin sigue en blanco, revisa la consola (F12)"
            echo "  y docker compose logs --tail 100 web mientras abres el panel con sesión iniciada."
            ;;
        1)
            echo "  El dominio no llega a la app (la app sí funciona). Revisa en Nginx que el 'server' con este"
            echo "  server_name tenga proxy_pass hacia 127.0.0.1:${LOCAL_PORT:-5001} en el bloque 'listen 443' (el de HTTPS),"
            echo "  que no lo esté atendiendo el sitio del otro front (default_server) y que el DNS apunte al VPS."
            ;;
        2)
            echo "  El proxy no deja pasar /_blazor/negotiate. Usa 'location /' para toda la app (no solo para '/')"
            echo "  y publica la tienda en la raíz de un dominio o subdominio (una ruta como /tienda no está soportada)."
            ;;
        3)
            echo "  La app funciona, pero el proxy corta el WebSocket. En el 'server' de Nginx de este dominio debe estar:"
            echo "      proxy_http_version 1.1;"
            echo "      proxy_set_header Upgrade    \$http_upgrade;"
            echo "      proxy_set_header Connection \$tempest_connection;   # map de deploy/nginx/tempest.conf"
            echo "  certbot copia la configuración al bloque 'listen 443': revisa ese bloque también."
            echo "  Si usas Cloudflare, activa Network → WebSockets."
            ;;
        4)
            echo "  El script funciona en el contenedor. Revisa qué sitio o regla de Nginx atiende /_framework/."
            ;;
    esac
fi

if command -v nginx >/dev/null 2>&1; then
    host="${PUBLIC_URL#*://}"
    host="${host%%/*}"
    echo
    echo "== Bloques de Nginx para $host (sudo nginx -T)"
    sudo -n nginx -T 2>/dev/null |
        awk -v h="$host" '/server_name/ && index($0, h) { show = 1 } show { print "  " $0 } /^\s*}\s*$/ && show { show = 0 }' |
        grep -E 'server_name|listen|proxy_pass|proxy_http_version|Upgrade|Connection|location' ||
        echo "  (ejecuta el script con sudo para ver la configuración de Nginx)"
fi

if [ "$local_ok" -ne 0 ]; then
    exit "$local_ok"
fi
exit "$public_ok"
