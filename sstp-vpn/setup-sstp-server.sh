#!/bin/bash

# =============================================================================
# Упрощенная установка SSTP VPN через Docker
# =============================================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

if [ "$EUID" -ne 0 ]; then
    log_error "Запустите скрипт от имени root (sudo)"
    exit 1
fi

# Параметры
ADMIN_PASSWORD=${ADMIN_PASS:-$(openssl rand -base64 12)}
VPN_USER=${VPN_USER:-vpnuser}
VPN_PASS=${VPN_PASS:-$(openssl rand -base64 12)}
VPN_PORT=${VPN_PORT:-443}

log_info "Установка SSTP VPN сервера через Docker..."

# Проверка Docker
if ! command -v docker &> /dev/null; then
    log_info "Установка Docker..."
    curl -fsSL https://get.docker.com | sh
    systemctl enable docker
    systemctl start docker
fi

# Создание директории
mkdir -p /opt/sstp-vpn

# Создание docker-compose.yml
cat > /opt/sstp-vpn/docker-compose.yml <<EOF
version: '3.8'

services:
  sstp-vpn:
    build: .
    container_name: sstp-vpn-server
    restart: unless-stopped
    privileged: true
    ports:
      - "443:443"
      - "5555:5555"
      - "1194:1194/udp"
      - "1701:1701/udp"
      - "500:500/udp"
    environment:
      - ADMIN_PASSWORD=$ADMIN_PASSWORD
      - USER_USERNAME=$VPN_USER
      - USER_PASSWORD=$VPN_PASS
      - PSK=mysecretkey
    volumes:
      - ./config:/usr/local/vpnserver
    cap_add:
      - NET_ADMIN
    networks:
      - vpn-net

networks:
  vpn-net:
    driver: bridge
EOF

# Запуск
cd /opt/sstp-vpn
docker compose up -d --build

# Вывод информации
echo ""
echo "=========================================="
echo "  SSTP VPN сервер запущен!"
echo "=========================================="
echo ""
echo "Сервер: $(hostname -I | awk '{print $1}'):$VPN_PORT"
echo "Пользователь: $VPN_USER"
echo "Пароль: $VPN_PASS"
echo ""
echo "Управление:"
echo "  docker logs sstp-vpn-server"
echo "  docker exec -it sstp-vpn-server /bin/bash"
echo ""

exit 0
