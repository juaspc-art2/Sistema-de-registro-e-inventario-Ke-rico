# Imagen para Render (u otro host con Docker): sirve publicar/ con Apache y PHP 8.2
FROM php:8.2-apache

# pdo_mysql: base de datos; zip: ZipArchive de las exportaciones y respaldos
RUN apt-get update \
 && apt-get install -y --no-install-recommends libzip-dev \
 && docker-php-ext-install pdo_mysql zip \
 && rm -rf /var/lib/apt/lists/* \
 && a2enmod rewrite headers \
 && sed -i 's/80/${PORT}/' /etc/apache2/ports.conf /etc/apache2/sites-available/000-default.conf

# Render indica el puerto en PORT; Apache lo lee al arrancar
ENV PORT=10000

COPY publicar/ /var/www/html/
# Tras el proxy de Render toda petición llega desde ::1, así que el filtro de localhost de diagnostico.php no protege nada
RUN chown -R www-data:www-data /var/www/html/api/respaldos \
 && rm /var/www/html/api/diagnostico.php
