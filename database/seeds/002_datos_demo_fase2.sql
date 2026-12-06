-- =====================================================================
-- 002_datos_demo_fase2.sql
-- Datos de demostracion de la fase 2. Usa fechas relativas a hoy para que
-- la segmentacion (ultimos 90 dias, Anexo 6.1) siga funcionando con el tiempo.
--
-- - Carlos (74125896): 10 visitas mas, 12 en total -> Oro; afinidad Ruleta.
-- - Maria (72845963): comprobante de S/ 2,000 -> Plata; afinidad Blackjack.
--   Son historial previo al portal: no generan movimientos de puntos.
-- - Empleado de Marketing EMP003 (Diego Ramos), contrasena Demo2026!
-- - Promocion PROMO004 en Borrador, para probar la aprobacion.
-- =====================================================================
SET NOCOUNT ON;
GO

-- Visitas de Carlos en los ultimos 90 dias (Ruleta como juego preferido)
INSERT INTO VISITAS (fecha_visita, estado, CLIENTES_id_cliente, EMPLEADOS_id_empleado, JUEGOS_id_juego)
SELECT DATEADD(HOUR, 20, CAST(CAST(DATEADD(DAY, -d.n * 7, GETDATE()) AS DATE) AS DATETIME)),
       'Finalizada', c.id_cliente, e.id_empleado,
       (SELECT id_juego FROM JUEGOS WHERE nombre = CASE WHEN d.n % 4 = 0 THEN 'Poker' ELSE 'Ruleta' END)
FROM CLIENTES c
CROSS JOIN EMPLEADOS e
CROSS JOIN (VALUES (1), (2), (3), (4), (5), (6), (7), (8), (9), (10)) AS d (n)
WHERE c.dni = '74125896' AND e.codigo_empleado = 'EMP001';
GO

-- Comprobante de Maria en los ultimos 90 dias
INSERT INTO COMPROBANTES (tipo, numero, fecha_emision, total, CLIENTES_id_cliente)
SELECT 'Boleta', 'B001-000003', CAST(DATEADD(DAY, -20, GETDATE()) AS DATE), 2000.00, id_cliente
FROM CLIENTES WHERE dni = '72845963';

INSERT INTO DETALLE_COMPROBANTE (concepto, cantidad, precio_unitario, COMPROBANTES_id_comprobante)
SELECT 'Consumo en casino', 1, 2000.00, id_comprobante FROM COMPROBANTES WHERE numero = 'B001-000003';
GO

-- Empleado de Marketing
INSERT INTO USUARIOS (correo, password_hash, estado, ROLES_id_rol)
SELECT 'empleado3@atlanticcity.pe', '$2b$12$GnbW52jm.WaH.mj4mBrtBeJWk3rXZIQVm20QPrgi0.iafbbsiW2Cu', 'Activo', id_rol
FROM ROLES WHERE nombre = 'Empleado';

INSERT INTO EMPLEADOS (codigo_empleado, nombres, apellidos, cargo, USUARIOS_id_usuario, GERENCIAS_id_gerencia)
SELECT 'EMP003', 'Diego', 'Ramos', 'Analista de marketing', u.id_usuario, g.id_gerencia
FROM USUARIOS u CROSS JOIN GERENCIAS g
WHERE u.correo = 'empleado3@atlanticcity.pe' AND g.nombre = 'Marketing';
GO

-- Las promociones del modelo original no tienen autor: se asignan a Marketing
UPDATE PROMOCIONES
SET EMPLEADOS_id_autor = (SELECT id_empleado FROM EMPLEADOS WHERE codigo_empleado = 'EMP003')
WHERE EMPLEADOS_id_autor IS NULL;
GO

-- Promocion en Borrador, pendiente de aprobacion
INSERT INTO PROMOCIONES (codigo, nombre, descuento, descripcion, puntos_requeridos, cupos, fecha_inicio, fecha_fin,
                         estado, EMPLEADOS_id_autor)
SELECT 'PROMO004', 'Noche de ruleta VIP', 20.00,
       'Mesa reservada y anfitrion en la sala de ruleta para clientes Oro y VIP.', 300, 50,
       CAST(GETDATE() AS DATE), CAST(DATEADD(DAY, 30, GETDATE()) AS DATE), 'Borrador', id_empleado
FROM EMPLEADOS WHERE codigo_empleado = 'EMP003';

INSERT INTO PROMOCION_SEGMENTO (PROMOCIONES_id_promocion, SEGMENTOS_id_segmento)
SELECT p.id_promocion, s.id_segmento
FROM PROMOCIONES p CROSS JOIN SEGMENTOS s
WHERE p.codigo = 'PROMO004' AND s.nombre IN ('Oro', 'VIP');
GO
