#!/bin/bash
set -e

# Параметры из переменных окружения
ADMIN_PASSWORD=${ADMIN_PASSWORD:-$(openssl rand -base64 12)}
USER_USERNAME=${USER_USERNAME:-vpnuser}
USER_PASSWORD=${USER_PASSWORD:-$(openssl rand -base64 12)}
HUB_NAME=${HUB_NAME:-DEFAULT}
PSK=${PSK:-mysecretkey}
DOMAIN_NAME=${DOMAIN_NAME:-""}

# Правильные пути после make install
VPN_SERVER="/usr/vpnserver/vpnserver"
VPN_CMD="/usr/vpncmd/vpncmd"

# 1. Установка certbot, если указан домен
if [ ! -z "$DOMAIN_NAME" ]; then
    echo "Установка Certbot для домена $DOMAIN_NAME..."
    apt-get update -qq && apt-get install -y -qq certbot > /dev/null

    # Получение сертификата (режим standalone использует порт 80)
    echo "Запрос сертификата у Let's Encrypt..."
    certbot certonly --standalone --non-interactive --agree-tos \
        --email admin@$DOMAIN_NAME \
        -d $DOMAIN_NAME \
        --keep-until-expiring

    if [ -f "/etc/letsencrypt/live/$DOMAIN_NAME/fullchain.pem" ]; then
        echo "✅ Сертификат успешно получен!"

        # Конвертация для SoftEther (SoftEther любит PKCS12 или отдельные key/cert)
        # Мы просто скопируем файлы в папку vpnserver, чтобы vpncmd их увидел
        cp /etc/letsencrypt/live/$DOMAIN_NAME/fullchain.pem $VPN_DIR/server.crt
        cp /etc/letsencrypt/live/$DOMAIN_NAME/privkey.pem $VPN_DIR/server.key
        chmod 600 $VPN_DIR/server.*
    else
        echo "❌ Ошибка получения сертификата. Будет использован самоподписанный."
    fi
fi

echo "=========================================="
echo "  Настройка SoftEther VPN Server"
echo "=========================================="
echo ""

# Проверка наличия бинарных файлов
if [ ! -f "$VPN_SERVER" ]; then
    echo "Ошибка: vpnserver не найден по пути $VPN_SERVER"
    find /usr -name vpnserver 2>/dev/null
    exit 1
fi

if [ ! -f "$VPN_CMD" ]; then
    echo "Ошибка: vpncmd не найден по пути $VPN_CMD"
    find /usr -name vpncmd 2>/dev/null
    exit 1
fi

echo "Найденные файлы:"
ls -la $VPN_SERVER
ls -la $VPN_CMD
echo ""

echo "Параметры:"
echo "  Пользователь: $USER_USERNAME"
echo "  Пароль: $USER_PASSWORD"
echo "  Админ пароль: $ADMIN_PASSWORD"
echo "  PSK: $PSK"
echo ""

# Запуск сервера
echo "Запуск VPN сервера..."
$VPN_SERVER start
sleep 5

# Проверка, что сервер запустился
if ! pgrep -f vpnserver > /dev/null; then
    echo "Ошибка: VPN сервер не запустился"
    echo "Проверка логов:"
    cat /usr/vpnserver/vpn_server.log 2>/dev/null || true
    exit 1
fi

echo "✓ Сервер запущен успешно"

# 2. Установка пароля администратора (ОТДЕЛЬНАЯ КОМАНДА)
echo "Установка пароля администратора..."
$VPN_CMD localhost /SERVER <<EOF
ServerPasswordSet $ADMIN_PASSWORD
exit
EOF

#sleep 3

# Создание файла команд настройки
cat > /tmp/setup_commands.txt <<EOF
ServerPasswordSet $ADMIN_PASSWORD
HubCreate $HUB_NAME /PASSWORD:$ADMIN_PASSWORD
Hub $HUB_NAME
UserCreate $USER_USERNAME /GROUP:none /REALNAME:none /NOTE:none
UserPasswordSet $USER_USERNAME /PASSWORD:$USER_PASSWORD
SecureNatEnable
BridgeCreate $HUB_NAME /DEVICE:vpn_bridge /TAP:yes
SstpEnable yes
L2tpEnable yes
L2tpSetPSK $PSK
OpenVpnEnable yes /PORTS:1194
EOF

# Выполнение команд
echo "Настройка VPN..."
$VPN_CMD localhost /SERVER /PASSWORD:$ADMIN_PASSWORD < /tmp/setup_commands.txt

# Включение IP forwarding
echo 'net.ipv4.ip_forward = 1' >> /etc/sysctl.conf
sysctl -p

# Настройка SSTP на использование сертификата
if [ -f "$VPN_DIR/server.crt" ] && [ -f "$VPN_DIR/server.key" ]; then
    echo "Successfully authenticated via admin hub. Importing Certificate now.."
	# Import Certificate
	$VPN_CMD /server localhost /adminhub:"${HUBNAME}" /PASSWORD:"${ADMIN_PASSWORD}" /CMD ServerCertSet /LOADKEY:/etc/letsencrypt/live/"${DOMAIN_NAME}"/privkey.pem /LOADCERT:/etc/letsencrypt/live/"${DOMAIN_NAME}"/cert.pem
fi

#Включение WebUI
# $VPN_SERVER stop
# sleep 3
# vpncmd localhost:5555 /SERVER /PASSWORD:"${ADMIN_PASSWORD}" /CMD ConfigGet /tmp/vpn.conf
# sed -i 's/bool UseWebUI false/bool UseWebUI true/' /usr/vpnserver/vpn_server.config
# $VPN_SERVER start
# vpncmd localhost:5555 /SERVER /PASSWORD:"${ADMIN_PASSWORD}" /CMD ConfigSet /tmp/vpn.conf
# rm -f /tmp/vpn.conf

# Определение сетевого интерфейса
DEFAULT_IF=$(ip route show default | awk '/default/ {print $5}')
if [ -z "$DEFAULT_IF" ]; then
    DEFAULT_IF="eth0"
fi

echo "Сетевой интерфейс: $DEFAULT_IF"

# Настройка NAT
iptables -t nat -A POSTROUTING -s 192.168.30.0/24 -o $DEFAULT_IF -j MASQUERADE

# Сохранение информации о подключении
SERVER_IP=$(hostname -I | awk '{print $1}')
cat > /connection-info.txt <<EOF
========================================
  SSTP VPN Connection Information
========================================

Server Address: $SERVER_IP
Port: 443
Protocol: SSTP

Username: $USER_USERNAME
Password: $USER_PASSWORD

Admin Password: $ADMIN_PASSWORD
PSK (для L2TP): $PSK

Поддерживаемые протоколы:
- SSTP (порт 443)
- L2TP/IPsec (порт 1701/500)
- OpenVPN (порт 1194)

Управление:
- vpncmd: $VPN_CMD
- vpnserver: $VPN_SERVER
========================================
EOF

echo ""
cat /connection-info.txt
echo ""

# Поддержание работы контейнера
echo "VPN сервер работает. Мониторинг логов..."
#tail -f /usr/vpnserver/vpn_server.log

#tail -f  D*
tail -f /var/log/*
