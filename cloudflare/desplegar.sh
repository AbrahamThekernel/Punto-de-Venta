#!/usr/bin/env bash
# Publica la API del punto de venta en Cloudflare Workers + D1.
#
# Uso (desde esta carpeta):
#   ./desplegar.sh
#
# Hace todo lo necesario: login, base D1, wrangler.jsonc, deploy y prueba.
set -euo pipefail
cd "$(dirname "$0")"

DEMO_PASSWORD="${DEMO_PASSWORD:-demo123}"

echo
echo "== 1/5  Sesión de Cloudflare =="
WHOAMI="$(npx wrangler whoami 2>&1 || true)"
if printf '%s' "$WHOAMI" | grep -qi 'not authenticated'; then
  npx wrangler login
fi

echo
echo "== 2/5  Base de datos D1 =="
SALIDA="$(npx wrangler d1 create punto-venta-db 2>&1 || true)"
ID_BASE="$(printf '%s' "$SALIDA" | grep -oE '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}' | head -n1 || true)"
if [ -z "$ID_BASE" ]; then
  echo "La base ya existía o no se pudo crear; se busca su identificador..."
  ID_BASE="$(npx wrangler d1 list --json 2>/dev/null | node -e '
    let s = "";
    process.stdin.on("data", (d) => (s += d)).on("end", () => {
      const i = s.indexOf("["), j = s.lastIndexOf("]");
      if (i < 0 || j <= i) return;
      const lista = JSON.parse(s.slice(i, j + 1));
      const base = lista.find((b) => b.name === "punto-venta-db");
      if (base) process.stdout.write(base.uuid || base.database_id || "");
    });
  ')"
fi
if [ -z "$ID_BASE" ]; then
  echo "ERROR: no se encontró el database_id. Crea la base y cópialo en wrangler.jsonc." >&2
  exit 1
fi
echo "database_id: $ID_BASE"

echo
echo "== 3/5  Configuración =="
node -e '
  const fs = require("fs");
  const ruta = "wrangler.jsonc";
  const id = process.argv[1];
  const texto = fs.readFileSync(ruta, "utf8");
  fs.writeFileSync(ruta, texto.replace(/"database_id"\s*:\s*"[^"]*"/, `"database_id": "${id}"`));
' "$ID_BASE"
echo "wrangler.jsonc actualizado."

echo
echo "== 4/5  Publicación =="
SALIDA_DEPLOY="$(npx wrangler deploy 2>&1)"
echo "$SALIDA_DEPLOY"
URL="$(printf '%s' "$SALIDA_DEPLOY" | grep -oE 'https://[A-Za-z0-9.-]+\.workers\.dev' | head -n1 || true)"
if [ -z "$URL" ]; then
  echo "ERROR: no se pudo leer la URL publicada." >&2
  exit 1
fi
URL_API="$URL/api"
printf '%s' "$URL_API" > url.txt
echo "API publicada en: $URL_API"

echo
echo "== 5/5  Prueba de humo =="
DEMO_PASSWORD="$DEMO_PASSWORD" node pruebas.mjs "$URL_API" || PRUEBA_FALLO=1

echo
echo "============================================================"
echo " LISTO. URL de la API:"
echo "   $URL_API"
echo
echo " Compila el APK apuntando a esa API:"
echo "   flutter build apk --release --dart-define=API_URL=$URL_API"
echo "============================================================"
[ "${PRUEBA_FALLO:-0}" = "0" ] || echo "Aviso: alguna prueba falló. Revisa la salida anterior."
