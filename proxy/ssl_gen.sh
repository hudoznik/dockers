mkdir -p proxy{1,2,3}/certs

for i in 1 2 3; do
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
        -keyout proxy${i}/certs/server.key \
        -out proxy${i}/certs/server.crt \
        -subj "/CN=proxy${i}.local"
done