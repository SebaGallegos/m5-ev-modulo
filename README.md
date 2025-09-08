# Evaluación de Módulo 5

## Contexto

En una empresa de ventas, es necesario gestionar un inventario de productos que se van almacenando en diferentes proveedores, y a su vez, realizar transacciones de compra y venta. Para esto, se utiliza una base de datos relacional (RDBMS) para organizar toda la información de manera estructurada. El sistema debe permitir agregar productos, actualizar el inventario, registrar compras y ventas, y consultar los datos de manera eficiente.

## Entidades iniciales

- Productos: nombre, descripción, precio, cantidad en inventario.
- Proveedores: nombre, dirección, teléfono, email.
- Transacciones: tipo (compra o venta), fecha, cantidad, id de producto, id de proveedor.

## Modelo Entidad Relación (ER)

El modelo entidad-relación representa la gestión de inventario y transacciones en una empresa de ventas:

![Modelo ER](assets/img/mer.jpg)

## Modelo Relacional (Normalizado)

A partir del modelo anterior, se normaliza la base de datos de la siguiente manera:

- 1FN: Todos los atributos ya son atómicos, cumpliendo con la primera forma normal.

- 2FN: Todas las tablas dependen completamente de la clave primaria, pero se tuvo que crear una tabla adicional `Transacciones_Productos` para manejar la relación muchos a muchos entre transacciones y productos.

- 3FN: No hay dependencias transitivas en ninguna tabla, por lo que ya está en tercera forma normal.

![Modelo Relacional](assets/img/mr.jpg)

## Base de Datos

Se crea la base de datos con sus tablas correspondientes (haga clic en cada enlace para ver la línea correspondiente en el archivo SQL):

- [Definición de tablas](m5-evm.sql#L10)
- [Inserts y transacciones](m5-evm.sql#L58)
- [Consultas](m5-evm.sql#L165)

Si bien el trabajo cumple con lo solicitado, se emplearon conceptos avanzados como:

- Uso de PL/pgSQL: Para manejar por ejemplo las actualizaciones del inventario tras una transacción de compra o venta se utilizó un trigger y una función en PL/pgSQL para automatizar el proceso.

    Lo anterior también se empleó al momento de hacer un UPDATE para eliminar un producto de la base de datos si su stock llega a 0.

- Uso de `PERFORM ... FOR UPDATE`: En la [línea 79](m5-evm.sql#L82) del archivo SQL se utiliza `PERFORM ... FOR UPDATE` para bloquear la fila del producto que se está actualizando, asegurando que no haya conflictos de concurrencia (conocido en programación como "condición de carrera") si múltiples transacciones intentan modificar el mismo producto simultáneamente. Si bien para este ejercicio no es necesario es una buena práctica en entornos de producción.

