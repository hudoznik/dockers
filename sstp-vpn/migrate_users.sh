#!/bin/bash

# =============================================================================
# Скрипт миграции пользователей из L2TP/IPsec в SoftEther VPN
# =============================================================================

CONTAINER_NAME="sstp-vpn-server"
OLD_USERS_FILE="${1:-/opt/users_l2tp.txt}"  # Файл со старыми пользователями
HUB_NAME="DEFAULT"

# Проверка наличия файла
if [ ! -f "$OLD_USERS_FILE" ]; then
    echo "Ошибка: Файл $OLD_USERS_FILE не найден!"
    echo "Использование: $0 <path_to_old_users_file>"
    exit 1
fi

echo "Начало миграции пользователей из $OLD_USERS_FILE..."
echo "Целевой контейнер: $CONTAINER_NAME"
echo ""

COUNT=0
ERRORS=0

while IFS=' ' read -r username password rest; do
    # Пропуск комментариев и пустых строк
    [[ -z "$username" || "$username" =~ ^# ]] && continue
    
    # Очистка от лишних символов (звездочек и т.д.)
    username=$(echo "$username" | tr -d '*')
    password=$(echo "$password" | tr -d '*' | tr -d '"')
    
    # Пропуск, если пароль пустой
    if [ -z "$password" ]; then
        echo "⚠️  Пропущено: $username (нет пароля)"
        continue
    fi

    echo "➡️  Добавление: $username"
    
    # Выполнение команд в контейнере SoftEther
    RESULT=$(docker exec -i $CONTAINER_NAME bash <<EOF 2>&1
cd /usr/vpncmd
./vpncmd localhost /SERVER <<CMDS
HubSelect $HUB_NAME
UserCreate $username /GROUP:none /REALNAME:none /NOTE:"Migrated from L2TP"
UserPasswordSet $username /PASSWORD:$password
exit
CMDS
EOF
)
    
    if echo "$RESULT" | grep -q "error\|Error\|failed"; then
        echo "   ❌ Ошибка при добавлении $username"
        echo "   Детали: $RESULT"
        ((ERRORS++))
    else
        echo "   ✅ Успешно добавлен $username"
        ((COUNT++))
    fi
    
done < "$OLD_USERS_FILE"

echo ""
echo "=========================================="
echo "Миграция завершена!"
echo "Добавлено пользователей: $COUNT"
echo "Ошибок: $ERRORS"
echo "=========================================="
