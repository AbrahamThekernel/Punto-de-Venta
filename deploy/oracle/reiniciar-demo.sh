#!/usr/bin/env bash
# Borra la base de la demo y la vuelve a crear con los datos de ejemplo.
# Uso: ./reiniciar-demo.sh
set -euo pipefail
cd "$(dirname "$0")"

if [ ! -f .env ]; then
  echo "Falta .env. Copia .env.example y define DOMAIN y DEMO_PASSWORD." >&2
  exit 1
fi

docker compose down
docker volume rm punto_de_venta_datos 2>/dev/null || true
docker compose up -d --build
echo "Base de demostración reiniciada. Caddy conserva su certificado."
