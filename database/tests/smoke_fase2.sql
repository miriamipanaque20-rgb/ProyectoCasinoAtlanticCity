-- =====================================================================
-- smoke_fase2.sql
-- Pruebas de humo de la fase 2 (segmentacion, promociones, canjes, avisos)
-- contra los datos demo. Corre dentro de una transaccion que se deshace al final.
-- Ejecutar: .\database\desplegar_local.ps1 -Recrear -Pruebas
-- =====================================================================
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @r TABLE (n INT IDENTITY, prueba NVARCHAR(300), ok BIT);
DECLARE @err INT, @txt NVARCHAR(400), @msg NVARCHAR(400);
DECLARE @hoy DATE = CAST(GETDATE() AS DATE);

BEGIN TRAN;

DECLARE @carlos INT = (SELECT id_cliente FROM CLIENTES WHERE dni = '74125896');
DECLARE @maria INT = (SELECT id_cliente FROM CLIENTES WHERE dni = '72845963');
DECLARE @oro INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Oro');
DECLARE @vip INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'VIP');
DECLARE @plata INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Plata');
DECLARE @bronce INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Bronce');
DECLARE @ruleta INT = (SELECT id_juego FROM JUEGOS WHERE nombre = 'Ruleta');
DECLARE @admin INT = (SELECT id_usuario FROM USUARIOS WHERE correo = 'admin@atlanticcity.pe');
DECLARE @emp003 INT = (SELECT id_empleado FROM EMPLEADOS WHERE codigo_empleado = 'EMP003');

-- Segmento vigente de un cliente (para las verificaciones)
CREATE TABLE #seg (id_cliente INT, id_segmento INT);
DECLARE @vigentes NVARCHAR(MAX) = N'
    DELETE #seg;
    INSERT #seg SELECT c.id_cliente, v.SEGMENTOS_id_segmento FROM CLIENTES c
    CROSS APPLY (SELECT TOP 1 cs.SEGMENTOS_id_segmento FROM CLIENTE_SEGMENTO cs
                 WHERE cs.CLIENTES_id_cliente = c.id_cliente AND cs.fecha_inicio <= CAST(GETDATE() AS DATE)
                   AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= CAST(GETDATE() AS DATE))
                 ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC) v;';

-- ---------------------------------------------------------------- 2.1 segmentacion
CREATE TABLE #rec (id_ejecucion INT, clientes_evaluados INT, cambios INT);
CREATE TABLE #ult (automatica_hoy BIT, id_ejecucion INT, fecha DATETIME, origen VARCHAR(20), clientes_evaluados INT, cambios INT);
CREATE TABLE #res (id_segmento INT, segmento VARCHAR(50), clientes INT);
CREATE TABLE #lc (id_cliente INT, nombres VARCHAR(80), apellidos VARCHAR(100), id_segmento INT, segmento VARCHAR(50),
                  segmento_desde DATE, visitas_90 INT, gasto_90 DECIMAL(12, 2), id_juego_afinidad INT, afinidad VARCHAR(100),
                  total INT);

INSERT #ult EXEC dbo.usp_Segmentacion_UltimaEjecucion;
INSERT @r SELECT N'2.1 sin ejecuciones previas: automatica_hoy = 0', CASE WHEN automatica_hoy = 0 AND id_ejecucion IS NULL THEN 1 ELSE 0 END FROM #ult;

INSERT #rec EXEC dbo.usp_Segmentacion_Recalcular 'Automatico';
INSERT @r SELECT N'2.1 primer recalculo: los clientes demo conservan su segmento (0 cambios)',
    CASE WHEN cambios = 0 AND clientes_evaluados = (SELECT COUNT(*) FROM CLIENTES) THEN 1 ELSE 0 END FROM #rec;
EXEC sp_executesql @vigentes;
INSERT @r VALUES (N'2.1 Carlos sigue Oro y Maria sigue Plata',
    CASE WHEN (SELECT id_segmento FROM #seg WHERE id_cliente = @carlos) = @oro
          AND (SELECT id_segmento FROM #seg WHERE id_cliente = @maria) = @plata THEN 1 ELSE 0 END);
DELETE #ult; INSERT #ult EXEC dbo.usp_Segmentacion_UltimaEjecucion;
INSERT @r SELECT N'2.1 queda registrada la ejecucion automatica de hoy',
    CASE WHEN automatica_hoy = 1 AND origen = 'Automatico' THEN 1 ELSE 0 END FROM #ult;

-- Cliente nuevo (Bronce) para los escenarios de reglas
CREATE TABLE #reg (id_cliente INT, id_usuario INT);
INSERT #reg EXEC dbo.usp_Clientes_Registrar N'70990001', N'Prueba', N'Segmentos', N'999111222', N'seg@correo.pe', N'h', NULL;
DECLARE @nuevo INT = (SELECT id_cliente FROM #reg);
DECLARE @usuario_nuevo INT = (SELECT id_usuario FROM #reg);

-- Actividad antigua: 30 visitas de hace 120 dias no cuentan
INSERT INTO VISITAS (fecha_visita, estado, CLIENTES_id_cliente, EMPLEADOS_id_empleado, JUEGOS_id_juego)
SELECT DATEADD(DAY, -120, GETDATE()), 'Finalizada', @nuevo, NULL, NULL FROM (SELECT TOP 30 1 x FROM sys.objects) t;
DELETE #rec; INSERT #rec EXEC dbo.usp_Segmentacion_Recalcular 'Manual', @admin;
EXEC sp_executesql @vigentes;
INSERT @r VALUES (N'2.1 actividad de hace mas de 90 dias no cuenta: sigue Bronce',
    CASE WHEN (SELECT id_segmento FROM #seg WHERE id_cliente = @nuevo) = @bronce THEN 1 ELSE 0 END);

-- 13 visitas recientes y poco gasto: Oro (su vigente se abrio hoy: se reemplaza)
INSERT INTO VISITAS (fecha_visita, estado, CLIENTES_id_cliente, EMPLEADOS_id_empleado, JUEGOS_id_juego)
SELECT DATEADD(DAY, -5, GETDATE()), 'Finalizada', @nuevo, NULL, @ruleta FROM (SELECT TOP 13 1 x FROM sys.objects) t;
DELETE #rec; INSERT #rec EXEC dbo.usp_Segmentacion_Recalcular 'Manual', @admin;
EXEC sp_executesql @vigentes;
INSERT @r VALUES (N'2.1 13 visitas en 90 dias: Oro',
    CASE WHEN (SELECT id_segmento FROM #seg WHERE id_cliente = @nuevo) = @oro AND (SELECT cambios FROM #rec) = 1 THEN 1 ELSE 0 END);
INSERT @r VALUES (N'2.1 vigente abierto hoy se reemplaza: una sola fila de segmento',
    CASE WHEN (SELECT COUNT(*) FROM CLIENTE_SEGMENTO WHERE CLIENTES_id_cliente = @nuevo) = 1 THEN 1 ELSE 0 END);

-- Maria con S/ 21,000 de gasto: VIP; su Plata (abierta antes de hoy) se cierra ayer
INSERT INTO COMPROBANTES (tipo, numero, fecha_emision, total, CLIENTES_id_cliente)
VALUES ('Boleta', 'SMOKE-0001', DATEADD(DAY, -3, @hoy), 21000.00, @maria);
DELETE #rec; INSERT #rec EXEC dbo.usp_Segmentacion_Recalcular 'Manual', @admin;
EXEC sp_executesql @vigentes;
INSERT @r VALUES (N'2.1 alto gasto y pocas visitas: VIP',
    CASE WHEN (SELECT id_segmento FROM #seg WHERE id_cliente = @maria) = @vip THEN 1 ELSE 0 END);
INSERT @r VALUES (N'2.1 historial: Plata cerrada ayer y VIP vigente desde hoy, un solo vigente',
    CASE WHEN EXISTS (SELECT 1 FROM CLIENTE_SEGMENTO WHERE CLIENTES_id_cliente = @maria AND SEGMENTOS_id_segmento = @plata
                      AND fecha_fin = DATEADD(DAY, -1, @hoy))
          AND EXISTS (SELECT 1 FROM CLIENTE_SEGMENTO WHERE CLIENTES_id_cliente = @maria AND SEGMENTOS_id_segmento = @vip
                      AND fecha_inicio = @hoy AND fecha_fin IS NULL)
          AND (SELECT COUNT(*) FROM CLIENTE_SEGMENTO WHERE CLIENTES_id_cliente = @maria
               AND (fecha_fin IS NULL OR fecha_fin >= @hoy)) = 1 THEN 1 ELSE 0 END);

DELETE #rec; INSERT #rec EXEC dbo.usp_Segmentacion_Recalcular 'Manual', @admin;
INSERT @r SELECT N'2.1 sin cambios en la actividad: el segundo recalculo no cambia nada', CASE WHEN cambios = 0 THEN 1 ELSE 0 END FROM #rec;
INSERT @r VALUES (N'2.1 la ejecucion manual registra al usuario',
    CASE WHEN EXISTS (SELECT 1 FROM SEGMENTACION_EJECUCIONES WHERE origen = 'Manual' AND USUARIOS_id_usuario = @admin) THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Segmentacion_Recalcular 'Otro'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.1 origen no valido devuelve 50801', CASE WHEN @err = 50801 THEN 1 ELSE 0 END);

INSERT #lc EXEC dbo.usp_Segmentacion_ListarClientes @oro, @ruleta;
INSERT @r SELECT N'2.1 clientes Oro con afinidad Ruleta incluye a Carlos y al cliente nuevo',
    CASE WHEN SUM(CASE WHEN id_cliente IN (@carlos, @nuevo) THEN 1 ELSE 0 END) = 2 AND MAX(afinidad) = 'Ruleta' THEN 1 ELSE 0 END FROM #lc;
INSERT @r SELECT N'2.1 afinidad, visitas y gasto de Carlos', CASE WHEN visitas_90 = 12 AND afinidad = 'Ruleta' AND gasto_90 > 0 THEN 1 ELSE 0 END
    FROM #lc WHERE id_cliente = @carlos;
INSERT #res EXEC dbo.usp_Segmentacion_Resumen;
INSERT @r SELECT N'2.1 resumen: suma de clientes por segmento = total de clientes, VIP primero',
    CASE WHEN SUM(clientes) = (SELECT COUNT(*) FROM CLIENTES) AND (SELECT TOP 1 segmento FROM #res) = 'VIP' THEN 1 ELSE 0 END FROM #res;

-- ---------------------------------------------------------------- 2.2 gestion de promociones
CREATE TABLE #promo_id (id_promocion INT);
CREATE TABLE #aprob (id_promocion INT, estado VARCHAR(20), avisos INT);
CREATE TABLE #trans (activadas INT, finalizadas INT, agotadas INT, avisos INT);
CREATE TABLE #pobt (id_promocion INT, codigo VARCHAR(20), nombre VARCHAR(100), descripcion VARCHAR(500), descuento DECIMAL(5, 2),
                    puntos_requeridos INT, cupos INT, cupos_disponibles INT, canjes INT, fecha_inicio DATE, fecha_fin DATE,
                    estado VARCHAR(20), autor VARCHAR(200), observacion_revision VARCHAR(500), fecha_aprobacion DATETIME,
                    segmentos_json NVARCHAR(200), segmentos NVARCHAR(200), aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2), id_juego INT, juego VARCHAR(100), motivo_suspension NVARCHAR(300), fecha_suspension DATETIME);
CREATE TABLE #plist (id_promocion INT, codigo VARCHAR(20), nombre VARCHAR(100), descuento DECIMAL(5, 2), puntos_requeridos INT,
                     cupos INT, cupos_disponibles INT, canjes INT, fecha_inicio DATE, fecha_fin DATE, estado VARCHAR(20),
                     autor VARCHAR(200), segmentos NVARCHAR(200), observacion_revision VARCHAR(500), fecha_aprobacion DATETIME,
                     total INT, aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2), id_juego INT, juego VARCHAR(100), motivo_suspension NVARCHAR(300), fecha_suspension DATETIME);
DECLARE @seg_oro_vip NVARCHAR(50) = CONCAT(N'[', @oro, N',', @vip, N']');
DECLARE @fin DATE = DATEADD(DAY, 30, @hoy);
DECLARE @p_nueva INT, @p004 INT = (SELECT id_promocion FROM PROMOCIONES WHERE codigo = 'PROMO004');
DECLARE @p001 INT = (SELECT id_promocion FROM PROMOCIONES WHERE codigo = 'PROMO001');
DECLARE @p002 INT = (SELECT id_promocion FROM PROMOCIONES WHERE codigo = 'PROMO002');

INSERT #promo_id EXEC dbo.usp_Promociones_Crear N'smoke01', N'Promo de prueba', N'Descripcion de prueba', 10, 100, 5,
    @hoy, @fin, @seg_oro_vip, @emp003;
SET @p_nueva = (SELECT id_promocion FROM #promo_id);
INSERT #pobt EXEC dbo.usp_Promociones_Obtener @p_nueva;
INSERT @r SELECT N'2.2 promocion valida: Borrador, codigo en mayusculas, autor y segmentos Oro y VIP',
    CASE WHEN estado = 'Borrador' AND codigo = 'SMOKE01' AND autor = 'Diego Ramos' AND segmentos = 'Oro, VIP'
          AND segmentos_json = CONCAT('[', @oro, ',', @vip, ']') THEN 1 ELSE 0 END FROM #pobt;

SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Crear N'promo001', N'X', N'Y', 5, 0, 1, @hoy, @fin, @seg_oro_vip; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 codigo repetido (sin distinguir mayusculas) devuelve 50601', CASE WHEN @err = 50601 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Crear N'SMOKE02', N'X', N'Y', 5, 0, 1, @fin, @hoy, @seg_oro_vip; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
INSERT @r VALUES (N'2.2 fechas invertidas devuelve 50602 con su mensaje',
    CASE WHEN @err = 50602 AND @msg = N'La fecha de fin no puede ser anterior a la fecha de inicio' THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Crear N'SMOKE03', N'X', N'Y', 5, 0, 1, @hoy, @fin, N'[]'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 sin segmentos devuelve 50603', CASE WHEN @err = 50603 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Crear N'SMOKE04', N'X', N'Y', 5, 0, 1, @hoy, @fin, N'[999]'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 segmento inexistente devuelve 50604', CASE WHEN @err = 50604 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Crear N'SMOKE05', N'X', N'Y', 150, 0, 1, @hoy, @fin, @seg_oro_vip; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 descuento fuera de 0-100 devuelve 50606', CASE WHEN @err = 50606 THEN 1 ELSE 0 END);

SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Actualizar @p001, N'PROMO001', N'X', N'Y', 5, 0, 1, @hoy, @fin, @seg_oro_vip; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 editar una promocion Activa devuelve 50610', CASE WHEN @err = 50610 THEN 1 ELSE 0 END);
SET @txt = CONCAT(N'[', @plata, N']');
EXEC dbo.usp_Promociones_Actualizar @p_nueva, N'SMOKE01', N'Promo editada', N'Desc', 12, 50, 5, @hoy, @fin, @txt;
DELETE #pobt; INSERT #pobt EXEC dbo.usp_Promociones_Obtener @p_nueva;
INSERT @r SELECT N'2.2 editar en Borrador cambia datos y segmentos',
    CASE WHEN nombre = 'Promo editada' AND segmentos = 'Plata' AND descuento = 12 THEN 1 ELSE 0 END FROM #pobt;

SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Devolver @p_nueva, @admin, N'   '; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 devolver sin observacion devuelve 50613', CASE WHEN @err = 50613 THEN 1 ELSE 0 END);
EXEC dbo.usp_Promociones_Devolver @p_nueva, @admin, N'Ajusta el descuento al 10%';
DELETE #pobt; INSERT #pobt EXEC dbo.usp_Promociones_Obtener @p_nueva;
INSERT @r SELECT N'2.2 devolver deja Borrador con la observacion visible',
    CASE WHEN estado = 'Borrador' AND observacion_revision = 'Ajusta el descuento al 10%' THEN 1 ELSE 0 END FROM #pobt;

DECLARE @oro_vip_clientes INT;
EXEC sp_executesql @vigentes;
SET @oro_vip_clientes = (SELECT COUNT(*) FROM #seg WHERE id_segmento IN (@oro, @vip));
INSERT #aprob EXEC dbo.usp_Promociones_Aprobar @p004, @admin;
INSERT @r SELECT N'2.2 aprobar una promocion vigente: pasa a Activa y avisa a cada cliente Oro y VIP',
    CASE WHEN estado = 'Activa' AND avisos = @oro_vip_clientes AND @oro_vip_clientes > 0 THEN 1 ELSE 0 END FROM #aprob;
INSERT @r VALUES (N'2.2 la aprobacion registra quien y cuando',
    CASE WHEN EXISTS (SELECT 1 FROM PROMOCIONES WHERE id_promocion = @p004 AND USUARIOS_id_aprobador = @admin
                      AND fecha_aprobacion IS NOT NULL) THEN 1 ELSE 0 END);
INSERT @r VALUES (N'2.2 los clientes Plata y Bronce no reciben el aviso',
    CASE WHEN NOT EXISTS (SELECT 1 FROM NOTIFICACIONES n INNER JOIN CLIENTES c ON c.USUARIOS_id_usuario = n.USUARIOS_id_usuario
                          INNER JOIN #seg s ON s.id_cliente = c.id_cliente
                          WHERE n.PROMOCIONES_id_promocion = @p004 AND s.id_segmento NOT IN (@oro, @vip)) THEN 1 ELSE 0 END);
INSERT #trans EXEC dbo.usp_Promociones_ActualizarEstados;
INSERT @r VALUES (N'2.2 volver a ejecutar las transiciones no duplica avisos',
    CASE WHEN (SELECT avisos FROM #trans) = 0
          AND (SELECT COUNT(*) FROM NOTIFICACIONES WHERE PROMOCIONES_id_promocion = @p004) = @oro_vip_clientes THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Aprobar @p004, @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 aprobar una promocion que no esta en Borrador devuelve 50611', CASE WHEN @err = 50611 THEN 1 ELSE 0 END);

-- Aprobada con inicio futuro: queda Aprobada y sin avisos
DELETE #promo_id;
SET @txt = CONCAT(N'[', @oro, N']');
DECLARE @manana DATE = DATEADD(DAY, 1, @hoy);
INSERT #promo_id EXEC dbo.usp_Promociones_Crear N'SMOKE06', N'Futura', N'Desc', 5, 0, 10, @manana, @fin, @txt, @emp003;
DECLARE @p_futura INT = (SELECT id_promocion FROM #promo_id);
DELETE #aprob; INSERT #aprob EXEC dbo.usp_Promociones_Aprobar @p_futura, @admin;
INSERT @r SELECT N'2.2 aprobar con inicio futuro: queda Aprobada y sin avisos',
    CASE WHEN estado = 'Aprobada' AND avisos = 0 THEN 1 ELSE 0 END FROM #aprob;

-- Finalizacion por fecha
UPDATE PROMOCIONES SET fecha_fin = DATEADD(DAY, -1, @hoy) WHERE id_promocion = @p002;
DELETE #trans; INSERT #trans EXEC dbo.usp_Promociones_ActualizarEstados;
INSERT @r VALUES (N'2.2 una promocion Activa vencida pasa a Finalizada',
    CASE WHEN (SELECT estado FROM PROMOCIONES WHERE id_promocion = @p002) = 'Finalizada' THEN 1 ELSE 0 END);

-- Aprobar una promocion ya vencida
DELETE #promo_id;
DECLARE @hace10 DATE = DATEADD(DAY, -10, @hoy), @hace2 DATE = DATEADD(DAY, -2, @hoy);
INSERT #promo_id EXEC dbo.usp_Promociones_Crear N'SMOKE07', N'Vencida', N'Desc', 5, 0, 10, @hace10, @hace2, @txt;
DECLARE @p_vencida INT = (SELECT id_promocion FROM #promo_id);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Aprobar @p_vencida, @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 aprobar una promocion vencida devuelve 50612', CASE WHEN @err = 50612 THEN 1 ELSE 0 END);

INSERT #plist EXEC dbo.usp_Promociones_Listar 'Borrador';
INSERT @r SELECT N'2.2 listar por Borrador: pendientes de aprobacion con autor',
    CASE WHEN COUNT(*) >= 2 AND SUM(CASE WHEN estado <> 'Borrador' THEN 1 ELSE 0 END) = 0
          AND SUM(CASE WHEN codigo = 'SMOKE01' AND autor = 'Diego Ramos' AND observacion_revision IS NOT NULL THEN 1 ELSE 0 END) = 1
         THEN 1 ELSE 0 END FROM #plist;

-- ---------------------------------------------------------------- 2.3 canjes
CREATE TABLE #canje (id_canje INT, saldo INT, cupos_disponibles INT, estado_promocion VARCHAR(20),
                     codigo VARCHAR(12), descuento DECIMAL(5, 2), vence DATE, aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2));
CREATE TABLE #disp (id_promocion INT, codigo VARCHAR(20), nombre VARCHAR(100), descripcion VARCHAR(500), descuento DECIMAL(5, 2),
                    puntos_requeridos INT, fecha_inicio DATE, fecha_fin DATE, cupos_disponibles INT, puntos_faltantes INT,
                    ya_canjeada BIT, aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2), juego VARCHAR(100));
DECLARE @p003 INT = (SELECT id_promocion FROM PROMOCIONES WHERE codigo = 'PROMO003');
DECLARE @saldo_carlos INT = (SELECT SUM(puntos) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos);
DECLARE @cupos_antes INT = (SELECT cupos FROM PROMOCIONES WHERE id_promocion = @p004)
    - (SELECT COUNT(*) FROM CANJES_PROMOCIONES WHERE PROMOCIONES_id_promocion = @p004);

-- Saldo insuficiente (PROMO004 requiere 300; Carlos tiene 70)
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_Registrar @carlos, @p004; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
INSERT @r VALUES (N'2.3 saldo insuficiente: 50707 con "Te faltan 230 puntos para esta promocion"',
    CASE WHEN @err = 50707 AND @msg = CONCAT(N'Te faltan ', 300 - @saldo_carlos, N' puntos para esta promoción') THEN 1 ELSE 0 END);
INSERT @r VALUES (N'2.3 el canje rechazado no deja cambios',
    CASE WHEN NOT EXISTS (SELECT 1 FROM CANJES_PROMOCIONES WHERE CLIENTES_id_cliente = @carlos AND PROMOCIONES_id_promocion = @p004)
          AND (SELECT SUM(puntos) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos) = @saldo_carlos THEN 1 ELSE 0 END);

-- Canje exitoso: se le abonan 600 puntos y canjea PROMO004 (300)
INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente) VALUES ('Acumulacion', 'Prueba', 600, GETDATE(), @carlos);
INSERT #canje EXEC dbo.usp_Canjes_Registrar @carlos, @p004;
INSERT @r SELECT N'2.3 canje exitoso: saldo baja 300 y un cupo menos',
    CASE WHEN saldo = @saldo_carlos + 600 - 300 AND cupos_disponibles = @cupos_antes - 1 AND estado_promocion = 'Activa' THEN 1 ELSE 0 END FROM #canje;
INSERT @r VALUES (N'2.3 queda el canje Completado y el movimiento "Canje: Noche de ruleta VIP"',
    CASE WHEN EXISTS (SELECT 1 FROM CANJES_PROMOCIONES WHERE CLIENTES_id_cliente = @carlos AND PROMOCIONES_id_promocion = @p004 AND estado = 'Completado')
          AND EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos AND tipo_movimiento = 'Canje'
                      AND puntos = -300 AND concepto = 'Canje: Noche de ruleta VIP') THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_Registrar @carlos, @p004; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.3 segundo canje de la misma promocion devuelve 50705', CASE WHEN @err = 50705 THEN 1 ELSE 0 END);
INSERT #disp EXEC dbo.usp_Promociones_ListarDisponibles @carlos;
INSERT @r SELECT N'2.3 la lista del cliente marca la promocion como ya canjeada',
    CASE WHEN ya_canjeada = 1 THEN 1 ELSE 0 END FROM #disp WHERE id_promocion = @p004;

-- Promocion de 0 puntos: canje sin movimiento
DECLARE @movs INT = (SELECT COUNT(*) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos);
DELETE #canje; INSERT #canje EXEC dbo.usp_Canjes_Registrar @carlos, @p003;
INSERT @r VALUES (N'2.3 promocion de 0 puntos: canje Completado sin movimiento de puntos',
    CASE WHEN (SELECT COUNT(*) FROM #canje) = 1
          AND (SELECT COUNT(*) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos) = @movs THEN 1 ELSE 0 END);

-- Otro nivel: un cliente Bronce no canjea una promocion de Oro y VIP
DELETE #reg;
INSERT #reg EXEC dbo.usp_Clientes_Registrar N'70990002', N'Cliente', N'Bronce', N'999111333', N'bronce@correo.pe', N'h', NULL;
DECLARE @bronce_cli INT = (SELECT id_cliente FROM #reg);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_Registrar @bronce_cli, @p004; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.3 promocion de otro segmento devuelve 50703', CASE WHEN @err = 50703 THEN 1 ELSE 0 END);

-- Promocion finalizada (PROMO002)
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_Registrar @maria, @p002; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.3 promocion no activa devuelve 50702', CASE WHEN @err = 50702 THEN 1 ELSE 0 END);

-- Ultimo cupo: pasa a Agotada y el siguiente recibe 50704
DELETE #promo_id;
SET @txt = CONCAT(N'[', @oro, N']');
INSERT #promo_id EXEC dbo.usp_Promociones_Crear N'SMOKE08', N'Un solo cupo', N'Desc', 5, 0, 1, @hoy, @fin, @txt, @emp003;
DECLARE @p_uno INT = (SELECT id_promocion FROM #promo_id);
DELETE #aprob; INSERT #aprob EXEC dbo.usp_Promociones_Aprobar @p_uno, @admin;
DELETE #canje; INSERT #canje EXEC dbo.usp_Canjes_Registrar @carlos, @p_uno;
INSERT @r SELECT N'2.3 el canje del ultimo cupo deja la promocion Agotada',
    CASE WHEN estado_promocion = 'Agotada' AND cupos_disponibles = 0
          AND (SELECT estado FROM PROMOCIONES WHERE id_promocion = @p_uno) = 'Agotada' THEN 1 ELSE 0 END FROM #canje;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_Registrar @nuevo, @p_uno; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
INSERT @r VALUES (N'2.3 sin cupos devuelve 50704 "Esta promocion ya no tiene cupos"',
    CASE WHEN @err = 50704 AND @msg = N'Esta promoción ya no tiene cupos' THEN 1 ELSE 0 END);

-- ---------------------------------------------------------------- 2.4 avisos
CREATE TABLE #noti (id_notificacion INT, mensaje VARCHAR(500), fecha DATETIME, estado VARCHAR(20), id_promocion INT, total INT,
                    id_incidencia INT);
CREATE TABLE #cuenta (no_leidas INT);
CREATE TABLE #marcadas (marcadas INT);
DECLARE @u_carlos INT = (SELECT USUARIOS_id_usuario FROM CLIENTES WHERE id_cliente = @carlos);
DECLARE @u_maria INT = (SELECT USUARIOS_id_usuario FROM CLIENTES WHERE id_cliente = @maria);

INSERT #noti EXEC dbo.usp_Notificaciones_ListarPorUsuario @u_carlos;
INSERT @r SELECT N'2.4 avisos de Carlos: el de PROMO004 primero, con su texto',
    CASE WHEN (SELECT TOP 1 id_promocion FROM #noti ORDER BY fecha DESC, id_notificacion DESC) IN (@p004, @p_uno)
          AND EXISTS (SELECT 1 FROM #noti WHERE id_promocion = @p004 AND mensaje = 'Tienes una nueva promoción: Noche de ruleta VIP'
                      AND estado = 'No leida') THEN 1 ELSE 0 END;
INSERT #cuenta EXEC dbo.usp_Notificaciones_ContarNoLeidas @u_carlos;
DECLARE @no_leidas INT = (SELECT no_leidas FROM #cuenta);
INSERT @r VALUES (N'2.4 la cuenta de no leidos coincide con la lista',
    CASE WHEN @no_leidas = (SELECT COUNT(*) FROM #noti WHERE estado = 'No leida') AND @no_leidas >= 1 THEN 1 ELSE 0 END);

-- Un usuario no marca avisos ajenos
DECLARE @aviso_carlos INT = (SELECT TOP 1 id_notificacion FROM #noti WHERE estado = 'No leida');
SET @txt = CONCAT(N'[', @aviso_carlos, N']');
INSERT #marcadas EXEC dbo.usp_Notificaciones_MarcarLeidas @u_maria, @txt;
INSERT @r VALUES (N'2.4 un usuario no puede marcar avisos de otro',
    CASE WHEN (SELECT marcadas FROM #marcadas) = 0
          AND (SELECT estado FROM NOTIFICACIONES WHERE id_notificacion = @aviso_carlos) = 'No leida' THEN 1 ELSE 0 END);

DELETE #marcadas; INSERT #marcadas EXEC dbo.usp_Notificaciones_MarcarLeidas @u_carlos;
DELETE #cuenta; INSERT #cuenta EXEC dbo.usp_Notificaciones_ContarNoLeidas @u_carlos;
INSERT @r VALUES (N'2.4 marcar todos como leidos deja 0 no leidos',
    CASE WHEN (SELECT marcadas FROM #marcadas) = @no_leidas AND (SELECT no_leidas FROM #cuenta) = 0 THEN 1 ELSE 0 END);
INSERT @r VALUES (N'2.4 los avisos del modelo original quedaron convertidos (Leida / No leida)',
    CASE WHEN NOT EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE estado NOT IN ('Leida', 'No leida')) THEN 1 ELSE 0 END);



-- ---------------------------------------------------------------- resumen de Marketing
CREATE TABLE #mres (por_aprobar INT, activas INT, canjes_mes INT, clientes INT);
INSERT #mres EXEC dbo.usp_Marketing_Resumen;
INSERT @r SELECT N'3.1 resumen de Marketing: por aprobar, activas, canjes del mes y clientes',
    CASE WHEN por_aprobar = (SELECT COUNT(*) FROM PROMOCIONES WHERE estado = 'Borrador')
          AND activas = (SELECT COUNT(*) FROM PROMOCIONES WHERE estado = 'Activa')
          AND canjes_mes >= 3 AND clientes = (SELECT COUNT(*) FROM CLIENTES) THEN 1 ELSE 0 END FROM #mres;

-- ---------------------------------------------------------------- fin
ROLLBACK;

SELECT n, CASE ok WHEN 1 THEN 'OK   ' ELSE 'FALLA' END AS resultado, prueba FROM @r ORDER BY n;
DECLARE @fallas INT = (SELECT COUNT(*) FROM @r WHERE ok = 0);
IF @fallas > 0
BEGIN
    SET @txt = CONCAT(N'Pruebas de humo fase 2: ', @fallas, N' falla(s).');
    THROW 59999, @txt, 1;
END
DECLARE @total INT = (SELECT COUNT(*) FROM @r);
PRINT CONCAT(N'Pruebas de humo fase 2: ', @total, N' OK.');
