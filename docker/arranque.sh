#!/bin/sh
# Arranque del contenedor: MariaDB (solo en 127.0.0.1) y después Apache en primer plano.
set -e

mkdir -p /run/mysqld && chown mysql:mysql /run/mysqld
# Memoria justa para la instancia gratis de Render: 512 MB compartidos con Apache.
# Sin puerto TCP: PHP entra por el socket, y el escáner de puertos de Render no la sondea cada segundo
mariadbd --user=mysql --skip-networking --innodb-buffer-pool-size=32M --performance-schema=OFF &

i=0
until mariadb-admin ping --silent 2>/dev/null; do
    i=$((i + 1))
    [ "$i" -lt 60 ] || { echo "MariaDB no arrancó en 60 s" >&2; exit 1; }
    sleep 1
done

# Contraseña nueva en cada arranque: no queda escrita en la imagen ni en el repositorio
KERICO_DB_PASS=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')
mariadb -e "ALTER USER 'kerico'@'localhost' IDENTIFIED BY '$KERICO_DB_PASS'"

# Estas variables mandan sobre las que tenga el servicio: la base es siempre la del contenedor.
# Con host localhost PDO usa el socket de pdo_mysql.default_socket (definido en el Dockerfile)
export KERICO_DB_HOST=localhost KERICO_DB_PORT=3306 KERICO_DB_NAME=kerico KERICO_DB_USER=kerico KERICO_DB_PASS
unset KERICO_DB_SSL_CA

exec apache2-foreground
