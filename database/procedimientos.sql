-- Procedimientos almacenados del CRUD de los módulos maestros.
-- Importar DESPUÉS de kerico.sql o kerico_seed.sql (esos scripts borran y recrean la base),
-- con la base kerico seleccionada:  mysql -u root kerico < database/procedimientos.sql
-- o en phpMyAdmin: seleccionar la base kerico > Importar.
--
-- Matriz CRUD (C = crear, R = leer, U = actualizar, D = borrado lógico a la papelera; restaurar = U)
--   categorias   R         sp_categoria_listar
--   productos    C R U D   sp_producto_crear, sp_producto_obtener, sp_producto_actualizar,
--                          sp_producto_eliminar, sp_producto_restaurar
--   proveedores  C R U D   sp_proveedor_crear, sp_proveedor_obtener, sp_proveedor_actualizar,
--                          sp_proveedor_eliminar, sp_proveedor_restaurar
--   clientes     C R       sp_cliente_crear, sp_cliente_obtener, sp_cliente_listar
--   usuarios     C R U D   sp_usuario_crear, sp_usuario_obtener, sp_usuario_actualizar,
--                          sp_usuario_cambiar_password, sp_usuario_eliminar, sp_usuario_restaurar
--   promociones  C R U D   sp_promocion_crear, sp_promocion_obtener, sp_promocion_actualizar,
--                          sp_promocion_eliminar, sp_promocion_restaurar
--
-- Las validaciones (campos obligatorios, únicos, permisos) y la bitácora siguen en PHP;
-- los procedimientos hacen la operación sobre la tabla. Los de crear devuelven el id nuevo.

SET NAMES utf8mb4;
-- Un procedimiento guarda el sql_mode con que se creó: se fija el mismo con que corre la aplicación
SET SQL_MODE = 'NO_ZERO_IN_DATE,NO_ZERO_DATE,NO_ENGINE_SUBSTITUTION';

DELIMITER $$

-- ===================== Categorías =====================

DROP PROCEDURE IF EXISTS sp_categoria_listar $$
CREATE PROCEDURE sp_categoria_listar()
BEGIN
  SELECT c.*,
         (SELECT COUNT(*) FROM productos p WHERE p.categoria_id = c.id AND p.deleted_at IS NULL) AS productos
  FROM categorias c
  WHERE c.deleted_at IS NULL
  ORDER BY c.nombre;
END $$

-- ===================== Productos =====================

DROP PROCEDURE IF EXISTS sp_producto_crear $$
CREATE PROCEDURE sp_producto_crear(
  IN p_sku VARCHAR(30), IN p_nombre VARCHAR(120), IN p_descripcion VARCHAR(255),
  IN p_categoria_id INT UNSIGNED, IN p_proveedor_id INT UNSIGNED, IN p_unidad_medida VARCHAR(20),
  IN p_precio_costo DECIMAL(12,2), IN p_precio_venta DECIMAL(12,2), IN p_iva_porcentaje DECIMAL(5,2),
  IN p_punto_reorden DECIMAL(12,3), IN p_stock_maximo DECIMAL(12,3), IN p_es_insumo TINYINT,
  IN p_imagen VARCHAR(180), IN p_activo TINYINT)
BEGIN
  -- Las existencias nacen en 0: el stock inicial entra como movimiento de inventario
  INSERT INTO productos
    (sku, nombre, descripcion, categoria_id, proveedor_id, unidad_medida, precio_costo,
     precio_venta, iva_porcentaje, stock_actual, punto_reorden, stock_maximo, es_insumo, imagen, activo)
  VALUES
    (p_sku, p_nombre, p_descripcion, p_categoria_id, p_proveedor_id, p_unidad_medida, p_precio_costo,
     p_precio_venta, p_iva_porcentaje, 0, p_punto_reorden, p_stock_maximo, p_es_insumo, p_imagen, p_activo);
  SELECT LAST_INSERT_ID() AS id;
END $$

DROP PROCEDURE IF EXISTS sp_producto_obtener $$
CREATE PROCEDURE sp_producto_obtener(IN p_id INT UNSIGNED)
BEGIN
  SELECT * FROM v_estado_inventario WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_producto_actualizar $$
CREATE PROCEDURE sp_producto_actualizar(
  IN p_id INT UNSIGNED,
  IN p_sku VARCHAR(30), IN p_nombre VARCHAR(120), IN p_descripcion VARCHAR(255),
  IN p_categoria_id INT UNSIGNED, IN p_proveedor_id INT UNSIGNED, IN p_unidad_medida VARCHAR(20),
  IN p_precio_costo DECIMAL(12,2), IN p_precio_venta DECIMAL(12,2), IN p_iva_porcentaje DECIMAL(5,2),
  IN p_punto_reorden DECIMAL(12,3), IN p_stock_maximo DECIMAL(12,3), IN p_es_insumo TINYINT,
  IN p_imagen VARCHAR(180), IN p_activo TINYINT)
BEGIN
  UPDATE productos SET
    sku = p_sku, nombre = p_nombre, descripcion = p_descripcion, categoria_id = p_categoria_id,
    proveedor_id = p_proveedor_id, unidad_medida = p_unidad_medida, precio_costo = p_precio_costo,
    precio_venta = p_precio_venta, iva_porcentaje = p_iva_porcentaje, punto_reorden = p_punto_reorden,
    stock_maximo = p_stock_maximo, es_insumo = p_es_insumo, imagen = p_imagen, activo = p_activo
  WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_producto_eliminar $$
CREATE PROCEDURE sp_producto_eliminar(IN p_id INT UNSIGNED)
BEGIN
  UPDATE productos SET activo = 0, deleted_at = NOW() WHERE id = p_id;
  -- Un producto en la papelera no debe seguir pidiendo reabastecimiento
  UPDATE alertas_stock SET estado = 'Resuelta', resuelta_en = NOW()
  WHERE producto_id = p_id AND estado <> 'Resuelta';
END $$

DROP PROCEDURE IF EXISTS sp_producto_restaurar $$
CREATE PROCEDURE sp_producto_restaurar(IN p_id INT UNSIGNED)
BEGIN
  UPDATE productos SET activo = 1, deleted_at = NULL WHERE id = p_id;
END $$

-- ===================== Proveedores =====================

DROP PROCEDURE IF EXISTS sp_proveedor_crear $$
CREATE PROCEDURE sp_proveedor_crear(
  IN p_nombre_empresa VARCHAR(120), IN p_nit VARCHAR(30), IN p_telefono VARCHAR(30),
  IN p_correo VARCHAR(120), IN p_direccion VARCHAR(180), IN p_contacto_nombre VARCHAR(120),
  IN p_tipo_productos VARCHAR(180), IN p_estado VARCHAR(20), IN p_calificacion DECIMAL(3,2),
  IN p_notas VARCHAR(255))
BEGIN
  INSERT INTO proveedores
    (nombre_empresa, nit, telefono, correo, direccion, contacto_nombre, tipo_productos, estado, calificacion, notas)
  VALUES
    (p_nombre_empresa, p_nit, p_telefono, p_correo, p_direccion, p_contacto_nombre, p_tipo_productos,
     p_estado, p_calificacion, p_notas);
  SELECT LAST_INSERT_ID() AS id;
END $$

-- Columnas calculadas gemelas de Proveedor::COLUMNAS (backend/modelo/Proveedor.php): si cambia una, cambiar las dos
DROP PROCEDURE IF EXISTS sp_proveedor_obtener $$
CREATE PROCEDURE sp_proveedor_obtener(IN p_id INT UNSIGNED)
BEGIN
  SELECT p.*,
         (SELECT COUNT(*) FROM productos pr WHERE pr.proveedor_id = p.id AND pr.deleted_at IS NULL) AS productos,
         (SELECT COUNT(*) FROM compras c WHERE c.proveedor_id = p.id) AS compras,
         (SELECT COALESCE(SUM(c.total), 0) FROM compras c WHERE c.proveedor_id = p.id AND c.estado = 'Recibida') AS monto_comprado,
         (SELECT MAX(c.fecha) FROM compras c WHERE c.proveedor_id = p.id) AS ultima_compra
  FROM proveedores p
  WHERE p.id = p_id AND p.deleted_at IS NULL;
END $$

DROP PROCEDURE IF EXISTS sp_proveedor_actualizar $$
CREATE PROCEDURE sp_proveedor_actualizar(
  IN p_id INT UNSIGNED,
  IN p_nombre_empresa VARCHAR(120), IN p_nit VARCHAR(30), IN p_telefono VARCHAR(30),
  IN p_correo VARCHAR(120), IN p_direccion VARCHAR(180), IN p_contacto_nombre VARCHAR(120),
  IN p_tipo_productos VARCHAR(180), IN p_estado VARCHAR(20), IN p_calificacion DECIMAL(3,2),
  IN p_notas VARCHAR(255))
BEGIN
  UPDATE proveedores SET
    nombre_empresa = p_nombre_empresa, nit = p_nit, telefono = p_telefono, correo = p_correo,
    direccion = p_direccion, contacto_nombre = p_contacto_nombre, tipo_productos = p_tipo_productos,
    estado = p_estado, calificacion = p_calificacion, notas = p_notas
  WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_proveedor_eliminar $$
CREATE PROCEDURE sp_proveedor_eliminar(IN p_id INT UNSIGNED)
BEGIN
  UPDATE proveedores SET estado = 'Inactivo', deleted_at = NOW() WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_proveedor_restaurar $$
CREATE PROCEDURE sp_proveedor_restaurar(IN p_id INT UNSIGNED)
BEGIN
  UPDATE proveedores SET estado = 'Activo', deleted_at = NULL WHERE id = p_id;
END $$

-- ===================== Clientes =====================

DROP PROCEDURE IF EXISTS sp_cliente_crear $$
CREATE PROCEDURE sp_cliente_crear(
  IN p_tipo_documento VARCHAR(5), IN p_documento VARCHAR(30), IN p_nombre VARCHAR(120),
  IN p_telefono VARCHAR(30), IN p_correo VARCHAR(120), IN p_direccion VARCHAR(180))
BEGIN
  INSERT INTO clientes (tipo_documento, documento, nombre, telefono, correo, direccion)
  VALUES (p_tipo_documento, p_documento, p_nombre, p_telefono, p_correo, p_direccion);
  SELECT LAST_INSERT_ID() AS id;
END $$

DROP PROCEDURE IF EXISTS sp_cliente_obtener $$
CREATE PROCEDURE sp_cliente_obtener(IN p_id INT UNSIGNED)
BEGIN
  SELECT * FROM clientes WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_cliente_listar $$
CREATE PROCEDURE sp_cliente_listar(IN p_busqueda VARCHAR(120))
BEGIN
  SELECT * FROM clientes
  WHERE deleted_at IS NULL
    AND (p_busqueda = ''
         OR nombre LIKE CONCAT('%', p_busqueda, '%')
         OR documento LIKE CONCAT('%', p_busqueda, '%'))
  ORDER BY nombre
  LIMIT 200;
END $$

-- ===================== Usuarios =====================

DROP PROCEDURE IF EXISTS sp_usuario_crear $$
CREATE PROCEDURE sp_usuario_crear(
  IN p_usuario VARCHAR(40), IN p_password_hash VARCHAR(255), IN p_nombre VARCHAR(80),
  IN p_apellido VARCHAR(80), IN p_tipo_documento VARCHAR(5), IN p_documento VARCHAR(30),
  IN p_fecha_nac DATE, IN p_correo VARCHAR(120), IN p_telefono VARCHAR(30), IN p_cargo VARCHAR(80),
  IN p_rol_id INT UNSIGNED, IN p_activo TINYINT)
BEGIN
  -- La contraseña llega ya cifrada con bcrypt desde PHP: nunca viaja en claro a la base
  INSERT INTO usuarios
    (usuario, password_hash, nombre, apellido, tipo_documento, documento, fecha_nac,
     correo, telefono, cargo, rol_id, activo)
  VALUES
    (p_usuario, p_password_hash, p_nombre, p_apellido, p_tipo_documento, p_documento, p_fecha_nac,
     p_correo, p_telefono, p_cargo, p_rol_id, p_activo);
  SELECT LAST_INSERT_ID() AS id;
END $$

-- Mismas columnas que Usuario::paginar (backend/modelo/Usuario.php): si cambia una, cambiar las dos
DROP PROCEDURE IF EXISTS sp_usuario_obtener $$
CREATE PROCEDURE sp_usuario_obtener(IN p_id INT UNSIGNED)
BEGIN
  SELECT u.*, r.nombre AS rol,
         (SELECT COUNT(*) FROM sesiones s WHERE s.usuario_id = u.id AND s.cerrada_en IS NULL) AS sesiones_activas
  FROM usuarios u
  JOIN roles r ON r.id = u.rol_id
  WHERE u.id = p_id AND u.deleted_at IS NULL;
END $$

DROP PROCEDURE IF EXISTS sp_usuario_actualizar $$
CREATE PROCEDURE sp_usuario_actualizar(
  IN p_id INT UNSIGNED,
  IN p_usuario VARCHAR(40), IN p_nombre VARCHAR(80), IN p_apellido VARCHAR(80),
  IN p_tipo_documento VARCHAR(5), IN p_documento VARCHAR(30), IN p_fecha_nac DATE,
  IN p_correo VARCHAR(120), IN p_telefono VARCHAR(30), IN p_cargo VARCHAR(80),
  IN p_rol_id INT UNSIGNED, IN p_activo TINYINT)
BEGIN
  UPDATE usuarios SET
    usuario = p_usuario, nombre = p_nombre, apellido = p_apellido, tipo_documento = p_tipo_documento,
    documento = p_documento, fecha_nac = p_fecha_nac, correo = p_correo, telefono = p_telefono,
    cargo = p_cargo, rol_id = p_rol_id, activo = p_activo
  WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_usuario_cambiar_password $$
CREATE PROCEDURE sp_usuario_cambiar_password(IN p_id INT UNSIGNED, IN p_password_hash VARCHAR(255))
BEGIN
  UPDATE usuarios SET password_hash = p_password_hash WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_usuario_eliminar $$
CREATE PROCEDURE sp_usuario_eliminar(IN p_id INT UNSIGNED)
BEGIN
  UPDATE usuarios SET activo = 0, deleted_at = NOW() WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_usuario_restaurar $$
CREATE PROCEDURE sp_usuario_restaurar(IN p_id INT UNSIGNED)
BEGIN
  UPDATE usuarios SET activo = 1, deleted_at = NULL WHERE id = p_id;
END $$

-- ===================== Promociones =====================

DROP PROCEDURE IF EXISTS sp_promocion_crear $$
CREATE PROCEDURE sp_promocion_crear(
  IN p_codigo VARCHAR(30), IN p_descripcion VARCHAR(180), IN p_tipo VARCHAR(12),
  IN p_valor DECIMAL(12,2), IN p_alcance VARCHAR(12), IN p_producto_id INT UNSIGNED,
  IN p_categoria_id INT UNSIGNED, IN p_monto_minimo DECIMAL(12,2), IN p_fecha_inicio DATE,
  IN p_fecha_fin DATE, IN p_usos_maximos INT UNSIGNED, IN p_requiere_autorizacion TINYINT,
  IN p_activa TINYINT, IN p_creado_por INT UNSIGNED)
BEGIN
  INSERT INTO promociones
    (codigo, descripcion, tipo, valor, alcance, producto_id, categoria_id, monto_minimo,
     fecha_inicio, fecha_fin, usos_maximos, requiere_autorizacion, activa, creado_por)
  VALUES
    (p_codigo, p_descripcion, p_tipo, p_valor, p_alcance, p_producto_id, p_categoria_id, p_monto_minimo,
     p_fecha_inicio, p_fecha_fin, p_usos_maximos, p_requiere_autorizacion, p_activa, p_creado_por);
  SELECT LAST_INSERT_ID() AS id;
END $$

DROP PROCEDURE IF EXISTS sp_promocion_obtener $$
CREATE PROCEDURE sp_promocion_obtener(IN p_id INT UNSIGNED)
BEGIN
  SELECT p.*, pr.nombre AS producto_nombre, c.nombre AS categoria_nombre
  FROM promociones p
  LEFT JOIN productos pr ON pr.id = p.producto_id
  LEFT JOIN categorias c ON c.id = p.categoria_id
  WHERE p.id = p_id AND p.deleted_at IS NULL;
END $$

DROP PROCEDURE IF EXISTS sp_promocion_actualizar $$
CREATE PROCEDURE sp_promocion_actualizar(
  IN p_id INT UNSIGNED,
  IN p_codigo VARCHAR(30), IN p_descripcion VARCHAR(180), IN p_tipo VARCHAR(12),
  IN p_valor DECIMAL(12,2), IN p_alcance VARCHAR(12), IN p_producto_id INT UNSIGNED,
  IN p_categoria_id INT UNSIGNED, IN p_monto_minimo DECIMAL(12,2), IN p_fecha_inicio DATE,
  IN p_fecha_fin DATE, IN p_usos_maximos INT UNSIGNED, IN p_requiere_autorizacion TINYINT,
  IN p_activa TINYINT)
BEGIN
  UPDATE promociones SET
    codigo = p_codigo, descripcion = p_descripcion, tipo = p_tipo, valor = p_valor, alcance = p_alcance,
    producto_id = p_producto_id, categoria_id = p_categoria_id, monto_minimo = p_monto_minimo,
    fecha_inicio = p_fecha_inicio, fecha_fin = p_fecha_fin, usos_maximos = p_usos_maximos,
    requiere_autorizacion = p_requiere_autorizacion, activa = p_activa
  WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_promocion_eliminar $$
CREATE PROCEDURE sp_promocion_eliminar(IN p_id INT UNSIGNED)
BEGIN
  UPDATE promociones SET activa = 0, deleted_at = NOW() WHERE id = p_id;
END $$

DROP PROCEDURE IF EXISTS sp_promocion_restaurar $$
CREATE PROCEDURE sp_promocion_restaurar(IN p_id INT UNSIGNED)
BEGIN
  UPDATE promociones SET activa = 1, deleted_at = NULL WHERE id = p_id;
END $$

DELIMITER ;
