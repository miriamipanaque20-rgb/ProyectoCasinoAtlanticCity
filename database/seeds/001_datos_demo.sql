-- =====================================================================
-- 001_datos_demo.sql
-- Datos de demostracion del modelo ATLANTIC_CITY.
-- Origen: lineas 720-1217 de ATLANTIC_CITY_ACTUALIZADO.sql (sin cambios).
-- Se ejecuta despues de las migraciones y los procedimientos almacenados.
-- Cambio respecto del original: las contrasenas HASH_DEMO_* se reemplazaron
-- por el hash bcrypt de la contrasena de desarrollo Demo2026! (ver database/README.md).
-- =====================================================================

-- =========================================
-- DATOS INICIALES DE ATLANTIC CITY
-- =========================================

-- 1. ROLES
INSERT INTO ROLES (nombre, descripcion)
VALUES
('Administrador', 'Acceso completo al sistema'),
('Cliente', 'Acceso al portal de clientes'),
('Empleado', 'Acceso al sistema interno');

GO

-- 2. SEGMENTOS
INSERT INTO SEGMENTOS (nombre, descripcion)
VALUES
('Bronce', 'Segmento inicial de clientes'),
('Plata', 'Clientes frecuentes'),
('Oro', 'Clientes preferentes'),
('VIP', 'Clientes exclusivos');

GO

-- 3. CATEGORIAS DE INCIDENCIAS
INSERT INTO CATEGORIAS_INCIDENCIAS (nombre)
VALUES
('Atencion al cliente'),
('Problemas con puntos'),
('Promociones'),
('Comprobantes'),
('Acceso a la cuenta');

GO

-- 4. USUARIOS
INSERT INTO USUARIOS
(correo, password_hash, estado, ROLES_id_rol)
SELECT
    'admin@atlanticcity.pe',
    '$2b$12$GnbW52jm.WaH.mj4mBrtBeJWk3rXZIQVm20QPrgi0.iafbbsiW2Cu',
    'Activo',
    id_rol
FROM ROLES WHERE nombre = 'Administrador'

UNION ALL

SELECT
    'cliente1@atlanticcity.pe',
    '$2b$12$GnbW52jm.WaH.mj4mBrtBeJWk3rXZIQVm20QPrgi0.iafbbsiW2Cu',
    'Activo',
    id_rol
FROM ROLES WHERE nombre = 'Cliente'

UNION ALL

SELECT
    'cliente2@atlanticcity.pe',
    '$2b$12$GnbW52jm.WaH.mj4mBrtBeJWk3rXZIQVm20QPrgi0.iafbbsiW2Cu',
    'Activo',
    id_rol
FROM ROLES WHERE nombre = 'Cliente'

UNION ALL

SELECT
    'empleado1@atlanticcity.pe',
    '$2b$12$GnbW52jm.WaH.mj4mBrtBeJWk3rXZIQVm20QPrgi0.iafbbsiW2Cu',
    'Activo',
    id_rol
FROM ROLES WHERE nombre = 'Empleado'

UNION ALL

SELECT
    'empleado2@atlanticcity.pe',
    '$2b$12$GnbW52jm.WaH.mj4mBrtBeJWk3rXZIQVm20QPrgi0.iafbbsiW2Cu',
    'Activo',
    id_rol
FROM ROLES WHERE nombre = 'Empleado';

GO

-- 5. CLIENTES
INSERT INTO CLIENTES
(dni, nombres, apellidos, telefono, fecha_registro, USUARIOS_id_usuario)
SELECT
    '74125896',
    'Carlos',
    'Ramirez Torres',
    '987654321',
    '2026-11-01',
    id_usuario
FROM USUARIOS
WHERE correo = 'cliente1@atlanticcity.pe'

UNION ALL

SELECT
    '72845963',
    'Maria',
    'Lopez Fernandez',
    '976543210',
    '2026-11-02',
    id_usuario
FROM USUARIOS
WHERE correo = 'cliente2@atlanticcity.pe';

GO

-- GERENCIAS DE EJEMPLO
INSERT INTO GERENCIAS (nombre)
VALUES
('Servicio al Cliente'),
('Marketing'),
('Operaciones'),
('RRHH'),
('Desarrollo de Negocios'),
('TI');
GO

-- 6. EMPLEADOS
INSERT INTO EMPLEADOS
(codigo_empleado, nombres, apellidos, cargo, USUARIOS_id_usuario, GERENCIAS_id_gerencia)
SELECT
    'EMP001',
    'Jorge',
    'Mendoza Ruiz',
    'Supervisor',
    id_usuario,
    (SELECT id_gerencia FROM GERENCIAS WHERE nombre = 'Operaciones')
FROM USUARIOS
WHERE correo = 'empleado1@atlanticcity.pe'

UNION ALL

SELECT
    'EMP002',
    'Lucia',
    'Castillo Vega',
    'Atencion al cliente',
    id_usuario,
    (SELECT id_gerencia FROM GERENCIAS WHERE nombre = 'Servicio al Cliente')
FROM USUARIOS
WHERE correo = 'empleado2@atlanticcity.pe';

GO

-- JUEGOS DE EJEMPLO
INSERT INTO JUEGOS (nombre, descripcion)
VALUES
('Ruleta', 'Juego de mesa de ruleta'),
('Blackjack', 'Juego de cartas'),
('Poker', 'Juego de cartas');
GO

-- 7. VISITAS
INSERT INTO VISITAS
(fecha_visita, estado, CLIENTES_id_cliente, EMPLEADOS_id_empleado, JUEGOS_id_juego)
SELECT
    '2026-11-02 18:30:00',
    'Finalizada',
    C.id_cliente,
    E.id_empleado,
    (SELECT id_juego FROM JUEGOS WHERE nombre = 'Ruleta')
FROM CLIENTES C
CROSS JOIN EMPLEADOS E
WHERE C.dni = '74125896'
AND E.codigo_empleado = 'EMP001'

UNION ALL

SELECT
    '2026-11-03 20:15:00',
    'Finalizada',
    C.id_cliente,
    E.id_empleado,
    (SELECT id_juego FROM JUEGOS WHERE nombre = 'Blackjack')
FROM CLIENTES C
CROSS JOIN EMPLEADOS E
WHERE C.dni = '72845963'
AND E.codigo_empleado = 'EMP002'

UNION ALL

SELECT
    '2026-11-05 19:00:00',
    'Finalizada',
    C.id_cliente,
    E.id_empleado,
    (SELECT id_juego FROM JUEGOS WHERE nombre = 'Blackjack')
FROM CLIENTES C
CROSS JOIN EMPLEADOS E
WHERE C.dni = '74125896'
AND E.codigo_empleado = 'EMP002';

GO

-- 8. MOVIMIENTOS DE PUNTOS
INSERT INTO MOVIMIENTOS_PUNTOS
(tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
SELECT
    'Acumulacion',
    'Visita a sala',
    100,
    '2026-11-02 18:30:00',
    C.id_cliente,
    V.id_visita
FROM CLIENTES C
INNER JOIN VISITAS V
    ON C.id_cliente = V.CLIENTES_id_cliente
WHERE C.dni = '74125896'
AND V.fecha_visita = '2026-11-02 18:30:00'

UNION ALL

SELECT
    'Acumulacion',
    'Visita a sala',
    80,
    '2026-11-03 20:15:00',
    C.id_cliente,
    V.id_visita
FROM CLIENTES C
INNER JOIN VISITAS V
    ON C.id_cliente = V.CLIENTES_id_cliente
WHERE C.dni = '72845963'
AND V.fecha_visita = '2026-11-03 20:15:00'

UNION ALL

SELECT
    'Canje',
    'Canje de puntos',
    -30,
    '2026-11-05 19:00:00',
    C.id_cliente,
    V.id_visita
FROM CLIENTES C
INNER JOIN VISITAS V
    ON C.id_cliente = V.CLIENTES_id_cliente
WHERE C.dni = '74125896'
AND V.fecha_visita = '2026-11-05 19:00:00';

GO

-- 9. CLIENTE_SEGMENTO
INSERT INTO CLIENTE_SEGMENTO
(fecha_inicio, fecha_fin, CLIENTES_id_cliente, SEGMENTOS_id_segmento)
SELECT
    '2026-11-01',
    NULL,
    C.id_cliente,
    S.id_segmento
FROM CLIENTES C
CROSS JOIN SEGMENTOS S
WHERE C.dni = '74125896'
AND S.nombre = 'Oro'

UNION ALL

SELECT
    '2026-11-02',
    NULL,
    C.id_cliente,
    S.id_segmento
FROM CLIENTES C
CROSS JOIN SEGMENTOS S
WHERE C.dni = '72845963'
AND S.nombre = 'Plata';

GO


-- 10. PROMOCIONES
INSERT INTO PROMOCIONES
(codigo, nombre, descuento, descripcion, puntos_requeridos, cupos, fecha_inicio, fecha_fin, estado)
VALUES
('PROMO001', 'Descuento especial VIP', 15.00, 'Descuento para clientes del segmento Oro y VIP.', 500, 100, '2026-11-01', '2026-12-31', 'Activa'),
('PROMO002', 'Beneficio para clientes Plata', 10.00, 'Beneficio para clientes del segmento Plata.', 250, 150, '2026-11-01', '2026-12-31', 'Activa'),
('PROMO003', 'Promocion de bienvenida', 5.00, 'Promocion para nuevos clientes.', 0, 200, '2026-11-01', '2026-11-30', 'Activa');

GO

-- 11. CANJES_PROMOCIONES
INSERT INTO CANJES_PROMOCIONES
(fecha_canje, estado, CLIENTES_id_cliente, PROMOCIONES_id_promocion)
SELECT
    '2026-11-05 19:30:00',
    'Completado',
    C.id_cliente,
    P.id_promocion
FROM CLIENTES C
CROSS JOIN PROMOCIONES P
WHERE C.dni = '74125896'
AND P.codigo = 'PROMO001'

UNION ALL

SELECT
    '2026-11-06 20:00:00',
    'Completado',
    C.id_cliente,
    P.id_promocion
FROM CLIENTES C
CROSS JOIN PROMOCIONES P
WHERE C.dni = '72845963'
AND P.codigo = 'PROMO002';

GO


-- 12. INCIDENCIAS
INSERT INTO INCIDENCIAS
(numero_caso, tipo, asunto, descripcion, estado, respuesta_solucion,
 fecha_registro, fecha_cierre, CATEGORIAS_INCIDENCIAS_id_categoria,
 CLIENTES_id_cliente, EMPLEADOS_id_empleado)
SELECT
    'AC-1042',
    'Solicitud',
    'Consulta sobre puntos',
    'El cliente solicita informacion sobre su saldo de puntos.',
    'Resuelta',
    'Se verifico el saldo y se informo al cliente.',
    '2026-11-06 10:00:00',
    '2026-11-06 11:00:00',
    CAT.id_categoria,
    C.id_cliente,
    E.id_empleado
FROM CLIENTES C
CROSS JOIN CATEGORIAS_INCIDENCIAS CAT
CROSS JOIN EMPLEADOS E
WHERE C.dni = '74125896'
AND CAT.nombre = 'Problemas con puntos'
AND E.codigo_empleado = 'EMP002'

UNION ALL

SELECT
    'AC-1043',
    'Queja',
    'Problema con promocion',
    'El cliente reporta inconvenientes al aplicar una promocion.',
    'Pendiente',
    NULL,
    '2026-11-07 11:30:00',
    NULL,
    CAT.id_categoria,
    C.id_cliente,
    NULL
FROM CLIENTES C
CROSS JOIN CATEGORIAS_INCIDENCIAS CAT
WHERE C.dni = '72845963'
AND CAT.nombre = 'Promociones';

GO


-- ASIGNACION DE PROMOCIONES A SEGMENTOS
INSERT INTO PROMOCION_SEGMENTO (PROMOCIONES_id_promocion, SEGMENTOS_id_segmento)
SELECT P.id_promocion, S.id_segmento
FROM PROMOCIONES P CROSS JOIN SEGMENTOS S
WHERE P.codigo = 'PROMO001' AND S.nombre IN ('Oro', 'VIP')
UNION ALL
SELECT P.id_promocion, S.id_segmento
FROM PROMOCIONES P CROSS JOIN SEGMENTOS S
WHERE P.codigo = 'PROMO002' AND S.nombre = 'Plata'
UNION ALL
SELECT P.id_promocion, S.id_segmento
FROM PROMOCIONES P CROSS JOIN SEGMENTOS S
WHERE P.codigo = 'PROMO003' AND S.nombre IN ('Bronce', 'Plata', 'Oro', 'VIP');
GO

-- HISTORIAL DE CAMBIOS DE INCIDENCIAS
INSERT INTO HISTORIAL_INCIDENCIAS
(INCIDENCIAS_id_incidencia, EMPLEADOS_id_empleado, estado_anterior, estado_nuevo, comentario, fecha_cambio)
SELECT I.id_incidencia, E.id_empleado, 'Pendiente', 'Resuelta',
       'Se atendio la consulta del cliente.',
       '2026-11-06 11:00:00'
FROM INCIDENCIAS I CROSS JOIN EMPLEADOS E
WHERE I.numero_caso = 'AC-1042' AND E.codigo_empleado = 'EMP002';
GO

-- ADJUNTO DE EJEMPLO: RUTA FICTICIA, REEMPLAZAR POR URL REAL DEL ARCHIVO
INSERT INTO ADJUNTOS_INCIDENCIA
(INCIDENCIAS_id_incidencia, nombre_archivo, tipo_archivo, ruta_url, fecha_carga)
SELECT id_incidencia, 'captura_promocion.png', 'PNG',
       '/adjuntos/AC-1043/captura_promocion.png',
       '2026-11-07 11:35:00'
FROM INCIDENCIAS
WHERE numero_caso = 'AC-1043';
GO

-- 13. COMPROBANTES
INSERT INTO COMPROBANTES
(tipo, numero, fecha_emision, total, CLIENTES_id_cliente)
SELECT
    'Boleta',
    'B001-000001',
    '2026-11-05',
    150.00,
    id_cliente
FROM CLIENTES
WHERE dni = '74125896'

UNION ALL

SELECT
    'Boleta',
    'B001-000002',
    '2026-11-06',
    200.00,
    id_cliente
FROM CLIENTES
WHERE dni = '72845963';

GO


-- 14. DETALLE_COMPROBANTE
INSERT INTO DETALLE_COMPROBANTE
(concepto, cantidad, precio_unitario, COMPROBANTES_id_comprobante)
SELECT
    'Consumo en casino',
    1,
    100.00,
    id_comprobante
FROM COMPROBANTES
WHERE numero = 'B001-000001'

UNION ALL

SELECT
    'Servicio de restaurante',
    1,
    50.00,
    id_comprobante
FROM COMPROBANTES
WHERE numero = 'B001-000001'

UNION ALL

SELECT
    'Consumo en casino',
    2,
    75.00,
    id_comprobante
FROM COMPROBANTES
WHERE numero = 'B001-000002'

UNION ALL

SELECT
    'Servicio de restaurante',
    1,
    50.00,
    id_comprobante
FROM COMPROBANTES
WHERE numero = 'B001-000002';

GO

-- 15. NOTIFICACIONES
INSERT INTO NOTIFICACIONES
(mensaje, fecha, estado, USUARIOS_id_usuario)
SELECT
    'Bienvenido al programa de beneficios de Atlantic City.',
    '2026-11-10 09:00:00',
    'Enviada',
    id_usuario
FROM USUARIOS
WHERE correo = 'cliente1@atlanticcity.pe'

UNION ALL

SELECT
    'Tienes una nueva promocion disponible.',
    '2026-11-10 09:30:00',
    'Enviada',
    id_usuario
FROM USUARIOS
WHERE correo = 'cliente2@atlanticcity.pe'

UNION ALL

SELECT
    'Se ha registrado una nueva incidencia.',
    '2026-11-10 10:00:00',
    'Pendiente',
    id_usuario
FROM USUARIOS
WHERE correo = 'empleado2@atlanticcity.pe';

GO





