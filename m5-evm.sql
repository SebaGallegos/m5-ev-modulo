-- Evaluación de módulo 5

CREATE DATABASE evaluacion_m5;
\c evaluacion_m5;

-- Línea 10: Creación de tablas
-- Línea 58: Inserts y transacciones de compra y venta
-- Línea 165: Consultas

----- Creación de tablas -----

-- productos
CREATE TABLE IF NOT EXISTS productos (
     id SERIAL PRIMARY KEY,
     nombre VARCHAR(100) NOT NULL,
     descripcion VARCHAR(250) NOT NULL,
     precio NUMERIC(6,2) NOT NULL,
     cant_inventario INTEGER NOT NULL,

     CONSTRAINT chk_precio_negativo CHECK (precio > 0),
     CONSTRAINT chk_cant_inventario CHECK (cant_inventario >= 0)
);

-- Empresas
CREATE TYPE tipo_empresa AS ENUM ('cliente', 'proveedor');

CREATE TABLE IF NOT EXISTS empresas(
     id SERIAL PRIMARY KEY,
     nombre VARCHAR(100) NOT NULL,
     telefono VARCHAR(15) NOT NULL,
     direccion VARCHAR(100) NOT NULL,
     email VARCHAR(50) NOT NULL UNIQUE,
     tipo tipo_empresa NOT NULL
);

-- Transacciones
CREATE TABLE IF NOT EXISTS transacciones(
     id SERIAL PRIMARY KEY,
     tipo VARCHAR(20) NOT NULL,
     fecha TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
     id_empresa INTEGER NOT NULL,

     CONSTRAINT fk_empresa FOREIGN KEY (id_empresa) REFERENCES empresas(id) ON DELETE CASCADE
);

-- Transacciones_Productos
CREATE TABLE IF NOT EXISTS transacciones_productos(
     id SERIAL PRIMARY KEY,
     cantidad INTEGER NOT NULL,
     id_producto INTEGER NOT NULL,
     id_transaccion INTEGER NOT NULL,

     CONSTRAINT chk_cantidad CHECK (cantidad > 0),
     CONSTRAINT fk_producto FOREIGN KEY (id_producto) REFERENCES productos(id) ON DELETE CASCADE,
     CONSTRAINT fk_transaccion FOREIGN KEY (id_transaccion) REFERENCES transacciones(id) ON DELETE CASCADE
);

----- Inserts -----

-- Empresas
INSERT INTO empresas (nombre, telefono, direccion, email, tipo) VALUES
('Proveedor ABC', '123456789', 'Calle Proveedor 101', 'abc@proveedor.com', 'proveedor'),
('Cliente XYZ', '987654321', 'Avenida Cliente 202', 'xyz@cliente.com', 'cliente');

-- Productos
INSERT INTO productos (nombre, descripcion, precio, cant_inventario) VALUES
('Laptop', 'Laptop de última generación', 1200.00, 10),
('Mouse', 'Mouse óptico inalámbrico', 25.50, 5),
('Teclado', 'Teclado mecánico', 75.00, 30);

-- Función/trigger que actualiza el inventario
-- en cada compra o venta
-- aclaración: se usa la cláusula FOR UPDATE para bloquear la fila
-- a realizar el update, práctica recomendada para proteger
-- la integridad de los datos al editar varias veces de forma concurrente la misma
-- fila al mismo tiempo
CREATE OR REPLACE FUNCTION actualizar_inventario()
RETURNS TRIGGER AS $$
DECLARE
    tipo_transaccion VARCHAR(20);
BEGIN
    PERFORM * FROM productos WHERE id = NEW.id_producto FOR UPDATE;
    SELECT tipo INTO tipo_transaccion FROM transacciones WHERE id = NEW.id_transaccion;
    IF tipo_transaccion = 'compra' THEN
	UPDATE productos SET cant_inventario = cant_inventario + NEW.cantidad WHERE id = NEW.id_producto;
    ELSIF tipo_transaccion = 'venta' THEN
	UPDATE productos SET cant_inventario = cant_inventario - NEW.cantidad WHERE id = NEW.id_producto;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- En caso de volver al cargar el archivo sql, se elimina el trigger
-- si ya existe
DROP TRIGGER IF EXISTS tr_actualizar_inventario ON transacciones_productos;

CREATE TRIGGER tr_actualizar_inventario
AFTER INSERT ON transacciones_productos
FOR EACH ROW
EXECUTE FUNCTION actualizar_inventario();

-- Función/trigger que borra un producto
-- si su cant_inventario = 0
CREATE OR REPLACE FUNCTION eliminar_producto()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.cant_inventario = 0 THEN
	DELETE FROM productos WHERE id = NEW.id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS tr_eliminar_producto ON productos;

CREATE TRIGGER tr_eliminar_producto
AFTER UPDATE OF cant_inventario ON productos
FOR EACH ROW
EXECUTE FUNCTION eliminar_producto();

-- Caso 1: Transacción de compra y venta exitoso
BEGIN;

-- Compra de 20 unidades del producto 'Laptop' al proveedor 'Proveedor ABC'
INSERT INTO transacciones (tipo, id_empresa) VALUES ('compra', 1);
-- Al insertar en transacciones_productos, se activa el trigger que actualiza el inventario
-- en este caso, al tratarse de una compra, se suma la cantidad (20) al inventario
INSERT INTO transacciones_productos (cantidad, id_producto, id_transaccion) VALUES (20, 1, 1);

-- Venta de 5 unidades del producto 'Mouse' al cliente 'Cliente XYZ'
INSERT INTO transacciones (tipo, id_empresa) VALUES ('venta', 2);

-- Al insertar en transacciones_productos, se activa el trigger que actualiza el inventario
-- en este caso, al tratarse de una venta, se resta la cantidad (5) al inventario
-- Como después de la venta la cantidad en inventario del producto 'Mouse' será 0,
-- se activará el trigger que elimina el producto de la tabla productos
INSERT INTO transacciones_productos (cantidad, id_producto, id_transaccion) VALUES (5, 2, 2);

-- Si todo está bien, confirmamos la transacción
COMMIT;

-- Caso 2 al final del archivo para evitar la interrupción del flujo --

----- Consultas -----

-- 1. Recuperar todos los productos disponibles en el inventario
SELECT * FROM productos;

-- 2. Recuperar todos los proveedores que suministran productos específicos
-- DISTINCT se usa para evitar duplicados
-- Lo mejor en este caso es hacer una tabla intermedia que relacione
-- productos y proveedores
SELECT DISTINCT e.*
FROM empresas e
JOIN transacciones t ON e.id = t.id_empresa
JOIN transacciones_productos tp ON t.id = tp.id_transaccion
WHERE e.tipo = 'proveedor' AND tp.id_producto = 1;

-- 3. Consultar todas las transacciones realizadas en una fecha específica
SELECT * FROM transacciones
WHERE DATE(fecha) = '2025-09-06'; -- DATE() permite extraer solo la parte de la fecha

-- 4. Calcular el valor total de las compras realizadas
SELECT SUM(tp.cantidad * p.precio) AS valor_total_compras
FROM transacciones_productos tp
JOIN transacciones t ON tp.id_transaccion = t.id
JOIN productos p ON tp.id_producto = p.id
WHERE t.tipo = 'compra';

-- 5. Consulta que recupera el total de ventas de un producto durante el mes anterior
SELECT p.nombre, SUM(tp.cantidad) AS total_vendido
FROM transacciones_productos tp
JOIN transacciones t ON tp.id_transaccion = t.id
JOIN productos p ON tp.id_producto = p.id
WHERE t.tipo = 'venta'
   AND t.fecha >= date_trunc('month', CURRENT_DATE) - INTERVAL '1 month'
   AND t.fecha < date_trunc('month', CURRENT_DATE)
GROUP BY p.nombre;

-- 6. Recuperar el producto, proveedor, fecha y cantidad de todas las compras realizadas
SELECT 
  p.nombre AS producto,
  e.nombre AS proveedor,
  t.fecha,
  tp.cantidad
FROM transacciones_productos tp
JOIN productos p ON tp.id_producto = p.id
JOIN transacciones t ON tp.id_transaccion = t.id
JOIN empresas e ON t.id_empresa = e.id
WHERE t.tipo = 'compra';

-- Caso 2: Transacción de venta fallida por inventario insuficiente
BEGIN;

-- Venta de 35 unidades del producto 'Teclado' al cliente 'Cliente XYZ'
INSERT INTO transacciones (tipo, id_empresa) VALUES ('venta', 2);

-- Intento de insertar en transacciones_productos
-- Esto fallará porque la cantidad en inventario del producto 'Teclado' es 30
-- y estamos intentando vender 35 unidades
INSERT INTO transacciones_productos (cantidad, id_producto, id_transaccion) VALUES (35, 3, 3);

-- Si hay un error, revertimos la transacción
ROLLBACK;

-- aclaración:
-- Si bien al realizar ROLLBACK se revierten todos los cambios realizados a la BD
-- queda afectada la secuencia de los IDs de las tablas, por lo que
-- a partir de este punto, los IDs continuarán desde el último valor utilizado
-- representandose como "saltos" en los IDs.
-- por como funciona postgres no es posible resetear las secuencias
-- a menos que hagamos TRUNCATE, pero por obvias razones no es el caso