# Guía de instalación

## 1. Qué necesita

| Programa | Versión mínima | Para qué |
|---|---|---|
| XAMPP (Apache + MySQL/MariaDB + PHP) | PHP 8.0 | Servir la API y alojar la base de datos |
| Node.js | 20 | Solo si va a compilar el frontend usted mismo |

XAMPP trae PHP, Apache y MariaDB juntos; con eso basta para poner el sistema a funcionar.
Las extensiones que usa el backend (`pdo_mysql`, `mbstring`, `zip`, `json`) vienen
activadas por defecto en XAMPP.

---

## 2. Crear la base de datos

1. Inicie **XAMPP Control Panel** y pulse **Start** en **Apache** y en **MySQL**.
2. Abra <http://localhost/phpmyadmin>.
3. Vaya a la pestaña **Importar**.
4. Pulse **Seleccionar archivo** y elija `database/kerico_seed.sql`.
5. Pulse **Continuar**.
6. Seleccione la base **kerico** en el panel izquierdo, vuelva a **Importar** y cargue
   `database/procedimientos.sql`: son los 25 procedimientos almacenados del CRUD de productos,
   categorías, proveedores, clientes, usuarios y promociones. Sin ellos esos módulos no funcionan.

El script borra la base `kerico` si existe, la vuelve a crear y carga:

- 21 tablas y 1 vista de consulta
- 25 roles y 25 permisos (solo Administrador, Gerente, Cajero e Inventario tienen permisos asignados)
- 25 usuarios, entre ellos las 4 cuentas de prueba
- 25 categorías, 25 proveedores, 25 productos, 25 clientes y 25 promociones
- 25 compras, 25 ventas con su detalle y sus comprobantes, con fechas recientes: al importar,
  la semilla corre todas sus fechas para que la última venta quede en el día de ayer
- 129 movimientos de inventario, 25 alertas y la bitácora inicial

Si prefiere la consola:

```bash
mysql -u root < database/kerico_seed.sql
mysql -u root kerico < database/procedimientos.sql
```

### Los archivos SQL

| Archivo | Qué hace | Cuándo usarlo |
|---|---|---|
| `kerico_seed.sql` | Esquema, vistas y datos de arranque | Instalación normal y para volver al estado de demostración |
| `kerico.sql` | Solo esquema y vistas, sin una sola fila | Cuando quiera la base en blanco para cargar datos reales |
| `procedimientos.sql` | Los procedimientos almacenados del CRUD (y su matriz CRUD en el encabezado) | Siempre, después de cualquiera de los dos anteriores |

`kerico_seed.sql` y `kerico.sql` hacen `DROP DATABASE IF EXISTS kerico` y la vuelven a crear, así
que cualquiera de los dos se puede ejecutar las veces que haga falta. No se combinan entre sí: se
usa uno **o** el otro. Como al borrar la base también se borran los procedimientos, después de
cualquiera de los dos se importa siempre `procedimientos.sql`.

```bash
mysql -u root < database/kerico_seed.sql
mysql -u root kerico < database/procedimientos.sql
```

**Atención con `kerico.sql`:** deja la base sin usuarios, y el sistema no tiene registro
público ni instalador de primer arranque. Después de importarlo no podrá iniciar sesión
hasta que cargue al menos un usuario con su contraseña en formato bcrypt. Para la
sustentación y para probar, use siempre `kerico_seed.sql`.

---

## 3. Publicar el sistema

Copie la carpeta `publicar/` dentro de `htdocs` y renómbrela como prefiera. El nombre no
importa: la aplicación busca su API en la subcarpeta `api/`, siempre relativa a sí misma.

Debe quedar así:

```
htdocs\kerico\index.html
htdocs\kerico\config.js
htdocs\kerico\assets\
htdocs\kerico\marca\
htdocs\kerico\api\index.php
htdocs\kerico\api\modelo\
htdocs\kerico\api\nucleo\
```

Compruebe abriendo <http://localhost/kerico/api/>. Debe responder:

```json
{"ok":true,"datos":{"nombre":"API del Sistema de Registro e Inventario Ke-Rico!","version":"1.0.0","estado":"en línea"}}
```

Entre a <http://localhost/kerico/> con `admin` / `123`.

`config.js` viene vacío a propósito. Solo hay que tocarlo si pone la API en otro servidor
o en una ruta que no sea `api/` junto a la aplicación:

```js
window.KERICO_API = 'https://otro-servidor/ruta/api';
```

### Si su MySQL tiene contraseña o usa otro puerto

Por defecto el sistema se conecta a `127.0.0.1:3306` como `root` sin contraseña, que es la
configuración de fábrica de XAMPP. Si su servidor usa otros datos, defina estas variables
de entorno antes de iniciar Apache:

| Variable | Valor por defecto |
|---|---|
| `KERICO_DB_HOST` | `127.0.0.1` |
| `KERICO_DB_PORT` | `3306` |
| `KERICO_DB_NAME` | `kerico` |
| `KERICO_DB_USER` | `root` |
| `KERICO_DB_PASS` | *(vacío)* |

En XAMPP se agregan en `C:\xampp\apache\conf\httpd.conf`:

```apache
SetEnv KERICO_DB_USER root
SetEnv KERICO_DB_PASS su_contrasena
```

Reinicie Apache después de guardar.

---

## 4. Volver a compilar

Solo si modifica el código.

```bash
cd frontend
npm install
npm run build
cd ..
node herramientas/publicar.mjs
```

El primer comando regenera `frontend/dist/`; el segundo rearma `publicar/` con la vista y
el backend ya combinados.

---


## 5. Modo desarrollo

Útil para trabajar sobre el código sin copiar archivos cada vez.

**Terminal 1 — API:**

```bash
cd backend
php -S 127.0.0.1:8199 index.php
```

**Terminal 2 — Vista:**

```bash
cd frontend
npm install
npm run dev
```

Abra <http://localhost:5173>. Vite redirige `/api` al servidor PHP automáticamente.

Para ver los errores completos del backend durante el desarrollo:

```bash
set KERICO_DEBUG=1
```

---

## 6. Respaldo automático cada 24 horas

El sistema genera respaldos desde `Administración → Respaldos`, y también por consola:

```bash
php backend/tareas/respaldo.php
```

El script solo actúa si han pasado más de 24 horas desde el último respaldo correcto.
Para forzarlo:

```bash
php backend/tareas/respaldo.php --forzar
```

### Programarlo en Windows

1. Abra el **Programador de tareas**.
2. **Crear tarea básica** → nombre `Respaldo Ke-Rico`.
3. Desencadenador: **Diariamente**, a la hora de cierre del local.
4. Acción: **Iniciar un programa**
   - Programa: `C:\xampp\php\php.exe`
   - Argumentos: `C:\xampp\htdocs\kerico\api\tareas\respaldo.php`
5. Finalizar.

Los archivos quedan en `backend/respaldos/` y se descargan desde la pantalla de
Administración. Esa carpeta está protegida con un `.htaccess` que impide leerla
directamente desde el navegador.

Cada archivo se conserva 30 días: al generar un respaldo se borran del disco los más
viejos, y su fila sigue en la lista como historial. Si necesita guardar una copia por más
tiempo, descárguela.

### Restaurar un respaldo

```bash
mysql -u root kerico < backend/respaldos/kerico-20260914-020000.sql
```

El respaldo trae los datos, no la estructura: se restaura sobre una base que ya tenga las
tablas de la misma versión del sistema. No incluye las sesiones abiertas ni la propia
lista de respaldos.

---

## 7. Envío de correo (SMTP)

Con un servidor de correo configurado el sistema puede:

- **Enviar por correo todo lo que se descarga.** Junto a cada botón de descarga (comprobantes,
  reportes en PDF, CSV o Excel, respaldos) aparece el botón **✉ Correo**: pide la dirección
  de destino y envía el mismo archivo como adjunto. Exige el mismo permiso que la descarga.
- **Avisar las alertas de stock.** Cuando un producto pasa a stock bajo, crítico o agotado,
  llega un aviso al correo definido en `Administración → Configuración → Notificaciones por
  correo`. Admite varias direcciones separadas por coma; vacío significa no avisar.
- **Recuperar contraseñas.** «Olvidé mi contraseña» envía un código al correo registrado de
  la cuenta; con ese código se define la contraseña nueva en la misma pantalla.

Los correos salen en HTML con la identidad de la marca: colores, firma y logotipo según el
manual de identidad (C.09). Llevan además una versión de texto para los lectores que no
muestran HTML. El logotipo va dentro del mensaje (`backend/recursos/logo-correo.png`), así
que se ve aunque el lector bloquee las imágenes externas.

Sin servidor configurado nada de esto se rompe: el botón de correo no aparece, no salen
avisos y la recuperación de contraseña queda como solicitud para el administrador.

El servidor se define con variables de entorno, igual que la base de datos:

| Variable | Qué es | Ejemplo |
|---|---|---|
| `KERICO_SMTP_HOST` | Servidor SMTP. Vacío: correo desactivado | `smtp.gmail.com` |
| `KERICO_SMTP_PORT` | Puerto. `587` usa STARTTLS, `465` usa TLS directo | `587` |
| `KERICO_SMTP_USER` | Usuario de la cuenta | `tienda@gmail.com` |
| `KERICO_SMTP_PASS` | Contraseña de la cuenta | *(contraseña de aplicación)* |
| `KERICO_SMTP_FROM` | Remitente. Si falta se usa el usuario | `tienda@gmail.com` |

En XAMPP van en `C:\xampp\apache\conf\httpd.conf`, y hay que reiniciar Apache:

```apache
SetEnv KERICO_SMTP_HOST smtp.gmail.com
SetEnv KERICO_SMTP_PORT 587
SetEnv KERICO_SMTP_USER tienda@gmail.com
SetEnv KERICO_SMTP_PASS abcdabcdabcdabcd
```

Con Gmail la contraseña normal no sirve: active la verificación en dos pasos de la cuenta y
cree una **contraseña de aplicación** en <https://myaccount.google.com/apppasswords>.

El sistema nunca envía la contraseña por una conexión sin cifrar y comprueba el certificado
del servidor. La página de diagnóstico muestra si el correo quedó configurado. Un adjunto
puede pesar hasta 10 MB; lo que pese más se descarga. Cada usuario puede enviar hasta 30
archivos por hora, para que nadie agote el cupo diario de la cuenta de correo.

Una base creada con una versión anterior no tiene el ajuste del correo de avisos. Se agrega
sin perder datos con:

```sql
INSERT IGNORE INTO configuracion (clave, valor, tipo, descripcion) VALUES
  ('notificaciones_correo', '', 'texto', 'Correo que recibe las alertas de stock (vacío: no se envían)');
```

---

## 8. Problemas frecuentes

**«No hay conexión con el servidor»**
Apache o MySQL están apagados. Ábralos desde el XAMPP Control Panel.

**La página carga pero todo sale vacío**
La ruta de `config.js` no coincide con la carpeta del backend. Abra la consola del
navegador (F12); si ve errores 404 sobre `/api`, corrija `window.KERICO_API`.

**«Access denied for user 'root'»**
Su MySQL tiene contraseña. Siga el apartado *Si su MySQL tiene contraseña* del punto 3.
Si nunca le puso contraseña a XAMPP, lo más probable es que esté hablando con **otro**
servidor MySQL instalado aparte. Vea el punto siguiente.

**El MySQL de XAMPP no arranca, o arranca y la aplicación no conecta**

Otro servidor MySQL ya ocupa el puerto 3306. Es frecuente cuando la máquina tiene
instalado MySQL Server o MySQL Workbench por separado. Para comprobarlo, en PowerShell:

```powershell
Get-NetTCPConnection -LocalPort 3306 -State Listen | ForEach-Object { (Get-Process -Id $_.OwningProcess).Path }
```

Si la ruta no es `C:\xampp\mysql\bin\mysqld.exe`, hay conflicto. Tiene dos salidas:

*Opción A — dejar XAMPP en otro puerto (no toca el otro servidor):*

1. Abra `C:\xampp\mysql\bin\my.ini` y cambie las dos líneas `port=3306` por `port=3307`.
2. En `C:\xampp\phpMyAdmin\config.inc.php`, debajo de la línea del `host`, agregue:
   ```php
   $cfg['Servers'][$i]['port'] = '3307';
   ```
3. Al final de `C:\xampp\apache\conf\httpd.conf` agregue:
   ```apache
   SetEnv KERICO_DB_PORT 3307
   SetEnv KERICO_DB_HOST 127.0.0.1
   ```
4. Reinicie Apache y MySQL desde el panel de XAMPP.

*Opción B — liberar el 3306:* detenga el servicio del otro servidor desde
**Servicios** de Windows y póngalo en inicio manual. Así XAMPP toma el 3306 y no hace
falta ninguna de las líneas anteriores.

**PHP no carga ninguna extensión: «Call to undefined function mb_strlen» o «could not find driver»**

Ocurre cuando en la máquina hay **otra instalación de PHP** (por ejemplo vía scoop,
Laragon o Composer) que dejó la variable de entorno `PHP_INI_SCAN_DIR` apuntando a su
propia carpeta. El PHP de XAMPP carga primero su `php.ini` correcto y después el del otro
PHP, que sobrescribe `extension_dir` con una ruta relativa, y entonces ninguna extensión
carga.

Compruébelo abriendo `http://localhost/kerico/api/` y, si falla, creando un archivo
temporal `C:\xampp\htdocs\revisar.php`:

```php
<?php
echo php_ini_loaded_file(), PHP_EOL;
echo php_ini_scanned_files() ?: 'ninguno', PHP_EOL;
echo ini_get('extension_dir'), PHP_EOL;
```

Si la segunda línea muestra una ruta fuera de `C:\xampp`, esa es la causa. Para corregirlo:

```powershell
[Environment]::SetEnvironmentVariable('PHP_INI_SCAN_DIR', $null, 'User')
[Environment]::SetEnvironmentVariable('PHP_INI_SCAN_DIR', $null, 'Machine')
```

Cierre sesión en Windows o reinicie, y vuelva a iniciar Apache. La tercera línea debe
decir `C:\xampp\php\ext`. Borre el archivo `revisar.php` cuando termine.

**Al editar `php.ini` dejó de funcionar todo**

Si guardó el archivo con un editor que agrega BOM (la marca invisible `EF BB BF` al
inicio), PHP deja de leer la sección `[PHP]` y con ella todas las líneas `extension=`.
Guarde `php.ini` siempre como **UTF-8 sin BOM** o como ANSI. Lo mismo vale para
`config.js`.

**Las rutas de la API devuelven 404**
Falta el módulo de reescritura de Apache. Abra `httpd.conf`, quite el `#` de la línea
`LoadModule rewrite_module modules/mod_rewrite.so`, asegúrese de que el bloque
`<Directory "C:/xampp/htdocs">` tenga `AllowOverride All`, y reinicie Apache.

**«Token de seguridad inválido»**
La sesión se reinició en otra pestaña. Recargue la página y vuelva a entrar.

**Cuenta bloqueada**
Cinco intentos fallidos bloquean la cuenta 15 minutos. Otro administrador puede
desbloquearla desde `Administración → Usuarios`, o puede esperar a que venza.

**Se cerró la sesión sola**
Es el comportamiento esperado tras 15 minutos sin actividad. El tiempo se cambia en
`Administración → Configuración`, campo `sesion_minutos_inactividad`.


## 9. Llevar el proyecto a otra máquina

Requisitos en la máquina destino: **Apache con `mod_rewrite`**, **PHP 8.1 o superior** con
las extensiones `pdo_mysql`, `mbstring`, `json`, `fileinfo` y `zip`, y **MySQL o MariaDB**.
XAMPP trae todo eso de fábrica.

1. Importe `database/kerico_seed.sql` y después `database/procedimientos.sql` en la base `kerico`.
2. Copie la carpeta `publicar/` a `htdocs`, con el nombre que quiera.
3. Abra `http://localhost/<nombre>/`.

No hay que editar rutas ni recompilar. La aplicación resuelve la dirección de su API a
partir de su propia ubicación, así que funciona igual en `htdocs/kerico`, en
`htdocs/proyectos/inventario` o en un subdominio.

### Comprobar el entorno

`http://localhost/<nombre>/api/diagnostico.php` revisa versión de PHP, extensiones,
`mod_rewrite`, conexión a MySQL, las 21 tablas, la vista de inventario, los datos de arranque y el
juego de caracteres. Devuelve HTTP 500 mientras haya algo crítico sin resolver.
Solo responde desde el mismo equipo donde corre el servidor; desde otro equipo devuelve 404.

### Comprobar que publicar/ está al día

`publicar/` se arma desde `frontend/dist` y `backend/`. Si tocó código y no la regeneró,
esto lo detecta:

```bash
node herramientas/publicar.mjs --verificar
```
