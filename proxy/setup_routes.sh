#!/bin/bash

# Предполагаем, что у вас есть 3 разных шлюза
GW1="192.168.1.1"  # Замените на реальный шлюз 1
GW2="192.168.2.1"  # Замените на реальный шлюз 2
GW3="192.168.3.1"  # Замените на реальный шлюз 3

# Интерфейсы на хосте (замените на ваши)
IFACE1="eth0"
IFACE2="eth1"
IFACE3="eth2"

# Ждем запуска контейнеров
sleep 5

# Получаем ID контейнеров
PROXY1_ID=$(docker inspect -f '{{.Id}}' proxy1 | cut -c1-12)
PROXY2_ID=$(docker inspect -f '{{.Id}}' proxy2 | cut -c1-12)
PROXY3_ID=$(docker inspect -f '{{.Id}}' proxy3 | cut -c1-12)

# Настраиваем маршруты внутри контейнеров
docker exec $PROXY1_ID ip route del default || true
docker exec $PROXY1_ID ip route add default via $GW1 dev eth0

docker exec $PROXY2_ID ip route del default || true
docker exec $PROXY2_ID ip route add default via $GW2 dev eth0

docker exec $PROXY3_ID ip route del default || true
docker exec $PROXY3_ID ip route add default via $GW3 dev eth0

echo "Маршруты настроены!"
echo "Proxy1 -> $GW1"
echo "Proxy2 -> $GW2"
echo "Proxy3 -> $GW3"