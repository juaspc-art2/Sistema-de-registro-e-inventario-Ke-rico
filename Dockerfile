# Imagen para Render (u otro host con Docker): Apache + PHP 8.2 y MariaDB en el mismo contenedor.
# Cada arranque vuelve a cargar database/kerico_seed.sql y los procedimientos (docker/arranque.sh): los datos de
# demostración quedan con fechas de ese día y lo que se cambie se pierde cuando el contenedor se reinicia.
FROM php:8.2-apache

# pdo_mysql: base de datos; zip: ZipArchive de las exportaciones y respaldos;
# mariadb-server: la base, que admite los procedimientos almacenados.
# upgrade: parches de seguridad de Debian publicados después de la imagen base
RUN apt-get update \
 && apt-get upgrade -y \
 && apt-get install -y --no-install-recommends libzip-dev mariadb-server \
 && docker-php-ext-install pdo_mysql zip \
 && rm -rf /var/lib/apt/lists/* \
 && { [ -d /var/lib/mysql/mysql ] || mariadb-install-db --user=mysql --datadir=/var/lib/mysql; } \
 && a2enmod rewrite headers \
 && sed -i 's/80/${PORT}/' /etc/apache2/ports.conf /etc/apache2/sites-available/000-default.conf \
 && sed -i 's/MaxRequestWorkers.*/MaxRequestWorkers 10/' /etc/apache2/mods-available/mpm_prefork.conf \
 && sed -i 's/^ServerTokens .*/ServerTokens Prod/; s/^ServerSignature .*/ServerSignature Off/' /etc/apache2/conf-available/security.conf \
 && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
 && printf '%s\n' \
    'pdo_mysql.default_socket = /run/mysqld/mysqld.sock' \
    'expose_php = Off' \
    '; Mitigación de php.net (oct-2026, CVE-2026-109619 y CVE-2026-115560): la app no usa sesiones de PHP' \
    'session.upload_progress.enabled = 0' \
    > "$PHP_INI_DIR/conf.d/kerico.ini"

# Render indica el puerto en PORT; Apache lo lee al arrancar
ENV PORT=10000

COPY database/kerico_seed.sql database/procedimientos.sql /opt/bd/

COPY publicar/ /var/www/html/
# Tras el proxy de Render toda petición llega desde ::1, así que el filtro de localhost de diagnostico.php no protege nada
RUN chown -R www-data:www-data /var/www/html/api/respaldos \
 && rm /var/www/html/api/diagnostico.php

COPY docker/arranque.sh /usr/local/bin/arranque
CMD ["sh", "/usr/local/bin/arranque"]
