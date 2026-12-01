# Imagen para Render (u otro host con Docker): Apache + PHP 8.2 y MariaDB en el mismo contenedor.
# La base se carga al construir la imagen (kerico_seed.sql + procedimientos almacenados), así que cada
# arranque parte de los datos de demostración: lo que se cambie se pierde cuando el contenedor se reinicia.
FROM php:8.2-apache

# pdo_mysql: base de datos; zip: ZipArchive de las exportaciones y respaldos;
# mariadb-server: la base, que admite los procedimientos almacenados
RUN apt-get update \
 && apt-get install -y --no-install-recommends libzip-dev mariadb-server \
 && docker-php-ext-install pdo_mysql zip \
 && rm -rf /var/lib/apt/lists/* \
 && a2enmod rewrite headers \
 && sed -i 's/80/${PORT}/' /etc/apache2/ports.conf /etc/apache2/sites-available/000-default.conf \
 && sed -i 's/MaxRequestWorkers.*/MaxRequestWorkers 10/' /etc/apache2/mods-available/mpm_prefork.conf \
 && echo 'pdo_mysql.default_socket = /run/mysqld/mysqld.sock' > /usr/local/etc/php/conf.d/mariadb.ini

# Render indica el puerto en PORT; Apache lo lee al arrancar
ENV PORT=10000

COPY kerico_seed.sql database/procedimientos.sql /tmp/bd/
RUN mkdir -p /run/mysqld && chown mysql:mysql /run/mysqld \
 && { [ -d /var/lib/mysql/mysql ] || mariadb-install-db --user=mysql --datadir=/var/lib/mysql; } \
 && (mariadbd --user=mysql --skip-networking &) \
 && for i in $(seq 30); do mariadb-admin ping --silent && break; sleep 1; done \
 && mariadb < /tmp/bd/kerico_seed.sql \
 && mariadb kerico < /tmp/bd/procedimientos.sql \
 && mariadb -e "CREATE USER 'kerico'@'localhost'; GRANT ALL PRIVILEGES ON kerico.* TO 'kerico'@'localhost'" \
 && mariadb-admin shutdown \
 && while [ -e /run/mysqld/mysqld.pid ]; do sleep 1; done \
 && rm -rf /tmp/bd

COPY publicar/ /var/www/html/
# Tras el proxy de Render toda petición llega desde ::1, así que el filtro de localhost de diagnostico.php no protege nada
RUN chown -R www-data:www-data /var/www/html/api/respaldos \
 && rm /var/www/html/api/diagnostico.php

COPY docker/arranque.sh /usr/local/bin/arranque
CMD ["sh", "/usr/local/bin/arranque"]
