#!/usr/bin/env bash
# Prepara una VM Ubuntu de Oracle Cloud para ejecutar la API con Docker.
# Uso: bash deploy/oracle/install.sh
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
else
  if ! command -v sudo >/dev/null 2>&1; then
    echo "Necesitas sudo o ejecutar el script como root." >&2
    exit 1
  fi
  SUDO="sudo"
fi

echo "==> Actualizando paquetes"
$SUDO apt-get update
$SUDO DEBIAN_FRONTEND=noninteractive apt-get install -y \
  ca-certificates curl git iptables-persistent

if ! command -v docker >/dev/null 2>&1; then
  echo "==> Instalando Docker"
  $SUDO install -m 0755 -d /etc/apt/keyrings
  $SUDO curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    -o /etc/apt/keyrings/docker.asc
  $SUDO chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
    | $SUDO tee /etc/apt/sources.list.d/docker.list >/dev/null
  $SUDO apt-get update
  $SUDO DEBIAN_FRONTEND=noninteractive apt-get install -y \
    docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
else
  echo "==> Docker ya está instalado"
  if ! docker compose version >/dev/null 2>&1; then
    $SUDO DEBIAN_FRONTEND=noninteractive apt-get install -y docker-compose-plugin
  fi
fi

$SUDO systemctl enable --now docker

if [ "$(id -u)" -ne 0 ]; then
  $SUDO usermod -aG docker "$(id -un)"
fi

echo "==> Abriendo los puertos 80 y 443 en iptables"
for puerto in 80 443; do
  if ! $SUDO iptables -C INPUT -m state --state NEW -p tcp --dport "$puerto" -j ACCEPT 2>/dev/null; then
    # En las imágenes de Oracle el REJECT suele estar en la regla 6.
    $SUDO iptables -I INPUT 6 -m state --state NEW -p tcp --dport "$puerto" -j ACCEPT
  fi
done
$SUDO netfilter-persistent save

cat <<'FIN'

Listo. Cierra la sesión SSH y vuelve a entrar para usar Docker sin sudo.

Siguiente:
  git clone https://github.com/AbrahamThekernel/Punto-de-Venta.git
  cd Punto-de-Venta/deploy/oracle
  cp .env.example .env
  nano .env          # define DOMAIN y DEMO_PASSWORD
  docker compose up -d --build

Comprueba con:
  curl https://TU_DOMINIO/api/health
FIN
