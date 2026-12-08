FROM ubuntu:22.04

# Установка зависимостей
RUN apt-get update && \
    apt-get install -y \
    build-essential \
    wget \
    curl \
    libreadline-dev \
    libncurses5-dev \
    libssl-dev \
    zlib1g-dev \
    libsqlite3-dev \
    net-tools \
    iproute2 \
    iptables \
    libncurses-dev \
    git \
    mc \
    cmake \
    gcc \
    g++ \
    make \
    pkgconf \
    libsodium-dev 


ENV TZ=Europe/Moscow \
    DEBIAN_FRONTEND=noninteractive
RUN apt-get install -y -qq certbot

RUN rm -rf /var/lib/apt/lists/*

# Клонирование и сборка SoftEther VPN из исходников
RUN git clone https://github.com/SoftEtherVPN/SoftEtherVPN_Stable.git && \
    cd SoftEtherVPN_Stable && \
    git submodule init && git submodule update && \
    ./configure && \
    make -j$(nproc) && \
    make install

# Проверка установки
RUN ls -la /usr/vpnserver/vpnserver && \
    ls -la /usr/vpncmd/vpncmd

# Копирование скрипта настройки
COPY setup.sh /usr/local/bin/setup.sh
RUN chmod +x /usr/local/bin/setup.sh

# Порты
EXPOSE 80 443 5555 1194/udp 1701/udp 500/udp

# Запуск
CMD ["/usr/local/bin/setup.sh"]
