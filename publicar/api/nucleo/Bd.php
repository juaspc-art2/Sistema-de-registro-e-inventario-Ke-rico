<?php

declare(strict_types=1);

namespace Kerico\Nucleo;

use PDO;
use PDOException;
use RuntimeException;

final class Bd
{
    private static ?PDO $conexion = null;
    private static array $config = [];

    public static function configurar(array $config): void
    {
        self::$config = $config;
    }

    public static function conexion(): PDO
    {
        if (self::$conexion instanceof PDO) {
            return self::$conexion;
        }

        $c = self::$config;
        $dsn = sprintf(
            'mysql:host=%s;port=%d;dbname=%s;charset=%s',
            $c['host'],
            $c['puerto'],
            $c['nombre'],
            $c['charset']
        );

        $opciones = [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
            PDO::ATTR_STRINGIFY_FETCHES  => false,
            // El código mezcla date() de PHP con NOW() de MySQL: ambos deben usar el mismo reloj.
            // sql_mode fijo al del XAMPP donde se probó: MySQL 8 y las bases en la nube traen otro (ONLY_FULL_GROUP_BY, ANSI)
            PDO::MYSQL_ATTR_INIT_COMMAND => "SET time_zone = '" . date('P') . "', sql_mode = 'NO_ZERO_IN_DATE,NO_ZERO_DATE,NO_ENGINE_SUBSTITUTION'",
        ];
        if (($c['ssl_ca'] ?? '') !== '') {
            $opciones[PDO::MYSQL_ATTR_SSL_CA] = $c['ssl_ca'];
        }

        try {
            self::$conexion = new PDO($dsn, $c['usuario'], $c['password'], $opciones);
        } catch (PDOException $e) {
            throw new RuntimeException('No fue posible conectar con la base de datos: ' . $e->getMessage(), 500, $e);
        }

        return self::$conexion;
    }

    public static function consultar(string $sql, array $parametros = []): array
    {
        $sentencia = self::conexion()->prepare($sql);
        $sentencia->execute($parametros);
        return $sentencia->fetchAll();
    }

    public static function primero(string $sql, array $parametros = []): ?array
    {
        $sentencia = self::conexion()->prepare($sql);
        $sentencia->execute($parametros);
        $fila = $sentencia->fetch();
        return $fila === false ? null : $fila;
    }

    public static function valor(string $sql, array $parametros = [])
    {
        $sentencia = self::conexion()->prepare($sql);
        $sentencia->execute($parametros);
        $valor = $sentencia->fetchColumn();
        return $valor === false ? null : $valor;
    }

    public static function ejecutar(string $sql, array $parametros = []): int
    {
        $sentencia = self::conexion()->prepare($sql);
        $sentencia->execute($parametros);
        return $sentencia->rowCount();
    }

    // Ejecuta un procedimiento almacenado (database/procedimientos.sql) y devuelve las filas de su primer resultado.
    // $procedimiento es siempre un nombre fijo del código, nunca un dato del usuario
    public static function llamar(string $procedimiento, array $parametros = []): array
    {
        $marcas = implode(', ', array_fill(0, count($parametros), '?'));
        $sentencia = self::conexion()->prepare('CALL ' . $procedimiento . '(' . $marcas . ')');
        $sentencia->execute(array_values($parametros));
        $filas = $sentencia->columnCount() > 0 ? $sentencia->fetchAll() : [];
        // Todo CALL deja un resultado extra con su estado: se agota para que la siguiente consulta no falle
        while ($sentencia->nextRowset()) {
        }
        $sentencia->closeCursor();
        return $filas;
    }

    public static function insertar(string $sql, array $parametros = []): int
    {
        self::ejecutar($sql, $parametros);
        return (int) self::conexion()->lastInsertId();
    }

    public static function transaccion(callable $operacion)
    {
        $pdo = self::conexion();
        if ($pdo->inTransaction()) {
            return $operacion($pdo);
        }

        $pdo->beginTransaction();
        try {
            $resultado = $operacion($pdo);
            $pdo->commit();
            return $resultado;
        } catch (\Throwable $e) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            throw $e;
        }
    }
}
