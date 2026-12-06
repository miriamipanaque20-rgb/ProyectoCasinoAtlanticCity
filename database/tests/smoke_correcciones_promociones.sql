-- =====================================================================
-- smoke_correcciones_promociones.sql
-- Pruebas de humo del cambio OpenSpec `correcciones-y-promociones` (H3, H4, H5, H7):
-- anulacion de comprobantes, ajustes de puntos, suspension y reactivacion de promociones,
-- alcance y tope del beneficio y promociones dirigidas a un juego.
-- Todo dentro de una transaccion que se deshace al final.
-- Datos demo: Carlos (74125896) es Oro con afinidad Ruleta; Maria (72845963) es Plata con afinidad Blackjack.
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
DECLARE @u_carlos INT = (SELECT USUARIOS_id_usuario FROM CLIENTES WHERE id_cliente = @carlos);
DECLARE @u_maria INT = (SELECT USUARIOS_id_usuario FROM CLIENTES WHERE id_cliente = @maria);
DECLARE @admin INT = (SELECT TOP 1 u.id_usuario FROM USUARIOS u INNER JOIN ROLES r ON r.id_rol = u.ROLES_id_rol
                      WHERE r.nombre = 'Administrador' ORDER BY u.id_usuario);
DECLARE @oro INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Oro');
DECLARE @plata INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Plata');
DECLARE @ruleta INT = (SELECT id_juego FROM JUEGOS WHERE nombre = 'Ruleta');
DECLARE @saldo0 INT, @saldo1 INT;

-- ================================================================ H3: anulacion de comprobantes
CREATE TABLE #reg (id_comprobante INT, puntos INT, saldo INT);
CREATE TABLE #anul (id_comprobante INT, numero VARCHAR(30), puntos_descontados INT, saldo INT);
CREATE TABLE #lc (id_cliente INT, nombres VARCHAR(80), apellidos VARCHAR(100), id_segmento INT, segmento VARCHAR(50),
                  segmento_desde DATE, visitas_90 INT, gasto_90 DECIMAL(12, 2), id_juego_afinidad INT, afinidad VARCHAR(100),
                  total INT);
CREATE TABLE #comp (id_comprobante INT, tipo VARCHAR(20), numero VARCHAR(30), fecha_emision DATE, total DECIMAL(12, 2), puntos INT,
                    estado VARCHAR(20), motivo_anulacion NVARCHAR(300), fecha_anulacion DATETIME);

INSERT #lc EXEC dbo.usp_Segmentacion_ListarClientes @oro, NULL, 1, 100;
DECLARE @gasto0 DECIMAL(12, 2) = (SELECT gasto_90 FROM #lc WHERE id_cliente = @carlos);

INSERT #reg EXEC dbo.usp_Comprobantes_Registrar @carlos, N'Boleta', N'B999-000001', @hoy, 255.90;
DECLARE @k1 INT = (SELECT id_comprobante FROM #reg);
SET @saldo0 = (SELECT saldo FROM #reg);

DELETE #lc; INSERT #lc EXEC dbo.usp_Segmentacion_ListarClientes @oro, NULL, 1, 100;
INSERT @r SELECT N'3.0 un comprobante vigente cuenta como gasto',
    CASE WHEN gasto_90 = @gasto0 + 255.90 THEN 1 ELSE 0 END FROM #lc WHERE id_cliente = @carlos;

SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Anular @carlos, @k1, N'   ', @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.1 anular sin motivo se rechaza (50908)', CASE WHEN @err = 50908 THEN 1 ELSE 0 END);

SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Anular @maria, @k1, N'Otro cliente', @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.1 anular un comprobante de otro cliente responde no encontrado (50906)', CASE WHEN @err = 50906 THEN 1 ELSE 0 END);

INSERT #anul EXEC dbo.usp_Comprobantes_Anular @carlos, @k1, N'Monto mal digitado', @admin;
INSERT @r SELECT N'3.1 la anulacion descuenta los 25 puntos que abono el comprobante',
    CASE WHEN puntos_descontados = 25 AND saldo = @saldo0 - 25 AND numero = 'B999-000001' THEN 1 ELSE 0 END FROM #anul;
INSERT @r SELECT N'3.1 el comprobante queda Anulado con motivo, fecha y usuario',
    CASE WHEN estado = 'Anulado' AND motivo_anulacion = N'Monto mal digitado' AND fecha_anulacion IS NOT NULL
              AND USUARIOS_id_anulador = @admin THEN 1 ELSE 0 END FROM COMPROBANTES WHERE id_comprobante = @k1;
INSERT @r SELECT N'3.1 queda un movimiento de Ajuste de -25 con concepto "Anulacion B999-000001" y el abono original se conserva',
    CASE WHEN EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS WHERE COMPROBANTES_id_comprobante = @k1 AND tipo_movimiento = 'Ajuste'
                      AND puntos = -25 AND concepto = N'Anulación B999-000001')
          AND EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS WHERE COMPROBANTES_id_comprobante = @k1 AND tipo_movimiento = 'Acumulacion'
                      AND puntos = 25) THEN 1 ELSE 0 END;

SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Anular @carlos, @k1, N'Otra vez', @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.1 un comprobante anulado no se vuelve a anular (50907)', CASE WHEN @err = 50907 THEN 1 ELSE 0 END);

SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Registrar @carlos, N'Boleta', N'B999-000001', @hoy, 10; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.1 el numero de un comprobante anulado no se reutiliza (50901)', CASE WHEN @err = 50901 THEN 1 ELSE 0 END);

INSERT #comp EXEC dbo.usp_Comprobantes_ListarPorCliente @carlos;
INSERT @r SELECT N'3.2 la lista muestra el comprobante Anulado con su motivo y los puntos que abono',
    CASE WHEN estado = 'Anulado' AND motivo_anulacion = N'Monto mal digitado' AND puntos = 25 THEN 1 ELSE 0 END
    FROM #comp WHERE id_comprobante = @k1;
INSERT @r SELECT N'3.2 los demas comprobantes siguen Vigentes',
    CASE WHEN NOT EXISTS (SELECT 1 FROM #comp WHERE id_comprobante <> @k1 AND estado <> 'Vigente') THEN 1 ELSE 0 END;

DELETE #lc; INSERT #lc EXEC dbo.usp_Segmentacion_ListarClientes @oro, NULL, 1, 100;
INSERT @r SELECT N'3.3 el comprobante anulado ya no cuenta como gasto en la segmentacion',
    CASE WHEN gasto_90 = @gasto0 THEN 1 ELSE 0 END FROM #lc WHERE id_cliente = @carlos;

-- Saldo insuficiente: Maria registra un consumo y se queda sin puntos antes de la anulacion
DELETE #reg; INSERT #reg EXEC dbo.usp_Comprobantes_Registrar @maria, N'Factura', N'F999-000001', @hoy, 500;
DECLARE @k2 INT = (SELECT id_comprobante FROM #reg);
SET @saldo1 = (SELECT saldo FROM #reg);  -- el ajuste negativo pasa por variable
CREATE TABLE #aj (saldo INT);
SET @saldo1 = -@saldo1;
INSERT #aj EXEC dbo.usp_Puntos_Ajustar @maria, @saldo1, N'Deja el saldo en cero';
INSERT @r SELECT N'3.4 un ajuste puede dejar el saldo exactamente en cero', CASE WHEN saldo = 0 THEN 1 ELSE 0 END FROM #aj;
SET @err = 0; SET @msg = NULL;
BEGIN TRY EXEC dbo.usp_Comprobantes_Anular @maria, @k2, N'Error', @admin; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
INSERT @r VALUES (N'3.1 sin saldo para descontar, la anulacion se rechaza (50909) y el comprobante sigue Vigente',
    CASE WHEN @err = 50909 AND @msg LIKE N'%50 puntos%'
          AND (SELECT estado FROM COMPROBANTES WHERE id_comprobante = @k2) = 'Vigente' THEN 1 ELSE 0 END);

-- ================================================================ H3: ajuste manual de puntos
SET @err = 0; BEGIN TRY EXEC dbo.usp_Puntos_Ajustar @carlos, 0, N'Cero'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.4 un ajuste de 0 puntos se rechaza (50910)', CASE WHEN @err = 50910 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Puntos_Ajustar @carlos, 10001, N'Mucho'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.4 un ajuste mayor a 10,000 se rechaza (50910)', CASE WHEN @err = 50910 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Puntos_Ajustar @carlos, 40, NULL; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.4 un ajuste sin motivo se rechaza (50908)', CASE WHEN @err = 50908 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Puntos_Ajustar 999999, 40, N'X'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.4 un ajuste a un cliente inexistente responde no encontrado (50104)', CASE WHEN @err = 50104 THEN 1 ELSE 0 END);

SET @saldo0 = (SELECT SUM(puntos) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos);
DELETE #aj; INSERT #aj EXEC dbo.usp_Puntos_Ajustar @carlos, 40, N'Visita no registrada el 10/11';
INSERT @r SELECT N'3.4 sumar 40 puntos sube el saldo y deja un Ajuste con el motivo',
    CASE WHEN saldo = @saldo0 + 40 AND EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos
              AND tipo_movimiento = 'Ajuste' AND puntos = 40 AND concepto = N'Ajuste: Visita no registrada el 10/11')
         THEN 1 ELSE 0 END FROM #aj;
SET @err = 0; SET @saldo0 = @saldo0 + 40;
DECLARE @resta INT = -(@saldo0 + 1);
IF @resta >= -10000
BEGIN
    BEGIN TRY EXEC dbo.usp_Puntos_Ajustar @carlos, @resta, N'Demasiado'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
    INSERT @r VALUES (N'3.4 un ajuste que deja el saldo negativo se rechaza (50909)', CASE WHEN @err = 50909 THEN 1 ELSE 0 END);
END

CREATE TABLE #mov (id_movimiento INT, fecha DATETIME, concepto VARCHAR(150), tipo_movimiento VARCHAR(30), puntos INT, saldo INT, total INT);
INSERT #mov EXEC dbo.usp_Puntos_ListarMovimientos @carlos, NULL, NULL, N'Ajuste';
INSERT @r SELECT N'3.5 el historial filtra por el tipo Ajuste',
    CASE WHEN COUNT(*) = 2 AND MIN(tipo_movimiento) = 'Ajuste' AND MAX(tipo_movimiento) = 'Ajuste' THEN 1 ELSE 0 END FROM #mov;

SET @err = 0;
BEGIN TRY INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente) VALUES ('Regalo', 'X', 1, GETDATE(), @carlos); END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.6 el CHECK solo admite Acumulacion, Canje y Ajuste', CASE WHEN @err = 547 THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY UPDATE COMPROBANTES SET estado = 'Anulado' WHERE id_comprobante = @k2; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'3.6 la base impide un comprobante Anulado sin motivo ni fecha', CASE WHEN @err = 547 THEN 1 ELSE 0 END);

-- ================================================================ H5 y H7: alcance, tope y juego
CREATE TABLE #pid (id_promocion INT);
CREATE TABLE #est (id_promocion INT, estado VARCHAR(20), avisos INT);
DECLARE @seg NVARCHAR(50) = CONCAT(N'[', @oro, N',', @plata, N']');
DECLARE @seg_oro NVARCHAR(50) = CONCAT(N'[', @oro, N']');
DECLARE @ini DATE = DATEADD(DAY, -1, @hoy), @fin DATE = DATEADD(DAY, 10, @hoy);

SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Crear N'SMKH5A', N'X', N'Y', 10, 0, 5, @ini, @fin, @seg, NULL, N'Spa'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'5.1 un consumo fuera de la lista se rechaza (50615)', CASE WHEN @err = 50615 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Crear N'SMKH5B', N'X', N'Y', 10, 0, 5, @ini, @fin, @seg, NULL, N'Bar', 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'5.1 un tope de S/ 0 se rechaza (50616)', CASE WHEN @err = 50616 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Crear N'SMKH5C', N'X', N'Y', 10, 0, 5, @ini, @fin, @seg, NULL, N'Bar', 10, 999; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'7.1 un juego inexistente se rechaza (50617)', CASE WHEN @err = 50617 THEN 1 ELSE 0 END);

-- P1: Oro y Plata, Restaurante, tope S/ 50, solo para jugadores de Ruleta
INSERT #pid EXEC dbo.usp_Promociones_Crear N'SMKH7', N'Smoke ruleta', N'Prueba', 20, 0, 5, @ini, @fin, @seg, NULL, N'Restaurante', 50, @ruleta;
DECLARE @p1 INT = (SELECT id_promocion FROM #pid);
INSERT #est EXEC dbo.usp_Promociones_Aprobar @p1, @admin;
INSERT @r SELECT N'7.2 al aprobarla queda Activa', CASE WHEN estado = 'Activa' THEN 1 ELSE 0 END FROM #est;
INSERT @r VALUES (N'7.2 el aviso de activacion llega a Carlos (Oro, Ruleta) y no a Maria (Plata, Blackjack)',
    CASE WHEN EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE USUARIOS_id_usuario = @u_carlos AND PROMOCIONES_id_promocion = @p1)
          AND NOT EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE USUARIOS_id_usuario = @u_maria AND PROMOCIONES_id_promocion = @p1)
         THEN 1 ELSE 0 END);

CREATE TABLE #pobt (id_promocion INT, codigo VARCHAR(20), nombre VARCHAR(100), descripcion VARCHAR(500), descuento DECIMAL(5, 2),
                    puntos_requeridos INT, cupos INT, cupos_disponibles INT, canjes INT, fecha_inicio DATE, fecha_fin DATE,
                    estado VARCHAR(20), autor VARCHAR(200), observacion_revision VARCHAR(500), fecha_aprobacion DATETIME,
                    segmentos_json NVARCHAR(200), segmentos NVARCHAR(200), aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2),
                    id_juego INT, juego VARCHAR(100), motivo_suspension NVARCHAR(300), fecha_suspension DATETIME);
INSERT #pobt EXEC dbo.usp_Promociones_Obtener @p1;
INSERT @r SELECT N'5.2 el detalle trae el alcance, el tope y el juego',
    CASE WHEN aplica_a = 'Restaurante' AND tope_descuento = 50 AND id_juego = @ruleta AND juego = 'Ruleta' THEN 1 ELSE 0 END FROM #pobt;

CREATE TABLE #disp (id_promocion INT, codigo VARCHAR(20), nombre VARCHAR(100), descripcion VARCHAR(500), descuento DECIMAL(5, 2),
                    puntos_requeridos INT, fecha_inicio DATE, fecha_fin DATE, cupos_disponibles INT, puntos_faltantes INT,
                    ya_canjeada BIT, aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2), juego VARCHAR(100));
INSERT #disp EXEC dbo.usp_Promociones_ListarDisponibles @carlos;
INSERT @r SELECT N'7.3 Carlos (afinidad Ruleta) ve la promocion con alcance, tope y juego',
    CASE WHEN COUNT(*) = 1 AND MAX(aplica_a) = 'Restaurante' AND MAX(tope_descuento) = 50 AND MAX(juego) = 'Ruleta' THEN 1 ELSE 0 END
    FROM #disp WHERE id_promocion = @p1;
DELETE #disp; INSERT #disp EXEC dbo.usp_Promociones_ListarDisponibles @maria;
INSERT @r VALUES (N'7.3 Maria (afinidad Blackjack) no ve la promocion de Ruleta',
    CASE WHEN NOT EXISTS (SELECT 1 FROM #disp WHERE id_promocion = @p1) THEN 1 ELSE 0 END);

SET @err = 0; SET @msg = NULL;
BEGIN TRY EXEC dbo.usp_Canjes_Registrar @maria, @p1; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
INSERT @r VALUES (N'7.4 Maria no puede canjearla: es para clientes que juegan Ruleta (50713)',
    CASE WHEN @err = 50713 AND @msg = N'Esta promoción es para clientes que juegan Ruleta' THEN 1 ELSE 0 END);

CREATE TABLE #canje (id_canje INT, saldo INT, cupos_disponibles INT, estado_promocion VARCHAR(20),
                     codigo VARCHAR(12), descuento DECIMAL(5, 2), vence DATE, aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2));
INSERT #canje EXEC dbo.usp_Canjes_Registrar @carlos, @p1;
DECLARE @cod VARCHAR(12) = (SELECT codigo FROM #canje);
INSERT @r SELECT N'5.3 el canje de Carlos devuelve el codigo con alcance y tope',
    CASE WHEN codigo IS NOT NULL AND aplica_a = 'Restaurante' AND tope_descuento = 50 THEN 1 ELSE 0 END FROM #canje;

CREATE TABLE #cc (codigo VARCHAR(12), fecha_canje DATETIME, fecha_uso DATETIME, referencia_uso NVARCHAR(100),
                  codigo_promocion VARCHAR(20), promocion NVARCHAR(100), descuento DECIMAL(5, 2), vence DATE,
                  cliente NVARCHAR(200), dni VARCHAR(15), estado_codigo VARCHAR(20), aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2));
INSERT #cc EXEC dbo.usp_Canjes_ConsultarCodigo @cod;
INSERT @r SELECT N'5.4 la caja ve el alcance y el tope del codigo',
    CASE WHEN aplica_a = 'Restaurante' AND tope_descuento = 50 AND estado_codigo = 'Disponible' THEN 1 ELSE 0 END FROM #cc;
CREATE TABLE #mc (id_canje INT, codigo VARCHAR(12), fecha_canje DATETIME, fecha_uso DATETIME, id_promocion INT,
                  codigo_promocion VARCHAR(20), promocion NVARCHAR(100), descuento DECIMAL(5, 2), vence DATE, estado_codigo VARCHAR(20),
                  aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2));
INSERT #mc EXEC dbo.usp_Canjes_ListarPorCliente @carlos;
INSERT @r SELECT N'5.4 Mis codigos muestra el alcance y el tope',
    CASE WHEN aplica_a = 'Restaurante' AND tope_descuento = 50 THEN 1 ELSE 0 END FROM #mc WHERE codigo = @cod;

-- ================================================================ H4: suspension y reactivacion
INSERT #pid EXEC dbo.usp_Promociones_Crear N'SMKBOR', N'Smoke borrador', N'Prueba', 5, 0, 5, @ini, @fin, @seg_oro;
DECLARE @pb INT = (SELECT MAX(id_promocion) FROM #pid);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Suspender @pb, N'Motivo', @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'4.1 una promocion en Borrador no se suspende (50618)', CASE WHEN @err = 50618 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Suspender @p1, N'  ', @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'4.1 suspender sin motivo se rechaza (50619)', CASE WHEN @err = 50619 THEN 1 ELSE 0 END);

DELETE #est; INSERT #est EXEC dbo.usp_Promociones_Suspender @p1, N'Descuento mal configurado', @admin;
INSERT @r SELECT N'4.1 la promocion queda Suspendida con motivo, fecha y usuario',
    CASE WHEN estado = 'Suspendida' AND motivo_suspension = N'Descuento mal configurado' AND fecha_suspension IS NOT NULL
              AND USUARIOS_id_suspension = @admin THEN 1 ELSE 0 END FROM PROMOCIONES WHERE id_promocion = @p1;
INSERT @r SELECT N'4.2 se avisa la suspension a quienes recibieron la promocion (Carlos)',
    CASE WHEN e.avisos >= 1 AND EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE USUARIOS_id_usuario = @u_carlos
              AND PROMOCIONES_id_promocion IS NULL AND mensaje LIKE N'La promoción Smoke ruleta se suspendió.%')
         THEN 1 ELSE 0 END FROM #est e;
DELETE #disp; INSERT #disp EXEC dbo.usp_Promociones_ListarDisponibles @carlos;
INSERT @r VALUES (N'4.3 la promocion suspendida ya no aparece a los clientes',
    CASE WHEN NOT EXISTS (SELECT 1 FROM #disp WHERE id_promocion = @p1) THEN 1 ELSE 0 END);

DELETE #cc; INSERT #cc EXEC dbo.usp_Canjes_UsarCodigo @cod, N'Ticket SMK-1';
INSERT @r SELECT N'4.4 el codigo emitido antes de la suspension se usa normalmente',
    CASE WHEN estado_codigo = 'Usado' THEN 1 ELSE 0 END FROM #cc;

-- P2: Oro sin juego; Carlos la recibe, se suspende y se intenta canjear
DELETE #pid; INSERT #pid EXEC dbo.usp_Promociones_Crear N'SMKSUS', N'Smoke suspendida', N'Prueba', 5, 0, 5, @ini, @fin, @seg_oro;
DECLARE @p2 INT = (SELECT id_promocion FROM #pid);
DELETE #est; INSERT #est EXEC dbo.usp_Promociones_Aprobar @p2, @admin;
DELETE #est; INSERT #est EXEC dbo.usp_Promociones_Suspender @p2, N'Revisar cupos', @admin;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_Registrar @carlos, @p2; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'4.3 una promocion suspendida no se canjea (50702)', CASE WHEN @err = 50702 THEN 1 ELSE 0 END);

-- Las transiciones automaticas no tocan una Suspendida, aunque venza
UPDATE PROMOCIONES SET fecha_fin = DATEADD(DAY, -1, @hoy), fecha_inicio = DATEADD(DAY, -3, @hoy) WHERE id_promocion = @p2;
CREATE TABLE #trans (activadas INT, finalizadas INT, agotadas INT, avisos INT);
INSERT #trans EXEC dbo.usp_Promociones_ActualizarEstados;
INSERT @r SELECT N'4.5 una Suspendida que pasa su fecha de fin sigue Suspendida',
    CASE WHEN estado = 'Suspendida' THEN 1 ELSE 0 END FROM PROMOCIONES WHERE id_promocion = @p2;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Reactivar @p2, @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'4.6 una Suspendida vencida no se reactiva (50621)', CASE WHEN @err = 50621 THEN 1 ELSE 0 END);
UPDATE PROMOCIONES SET fecha_fin = @fin, fecha_inicio = @ini WHERE id_promocion = @p2;

SET @err = 0; BEGIN TRY EXEC dbo.usp_Promociones_Reactivar @pb, @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'4.6 solo se reactivan promociones Suspendidas (50620)', CASE WHEN @err = 50620 THEN 1 ELSE 0 END);

DELETE #est; INSERT #est EXEC dbo.usp_Promociones_Reactivar @p2, @admin;
INSERT @r SELECT N'4.6 al reactivarla vuelve a Activa y se limpia el motivo',
    CASE WHEN e.estado = 'Activa' AND p.motivo_suspension IS NULL THEN 1 ELSE 0 END
    FROM #est e INNER JOIN PROMOCIONES p ON p.id_promocion = e.id_promocion;
INSERT @r VALUES (N'4.7 Carlos (recibio la promocion y no la canjeo) recibe "disponible de nuevo"',
    CASE WHEN EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE USUARIOS_id_usuario = @u_carlos AND PROMOCIONES_id_promocion IS NULL
                      AND mensaje = N'La promoción Smoke suspendida está disponible de nuevo') THEN 1 ELSE 0 END);
DELETE #disp; INSERT #disp EXEC dbo.usp_Promociones_ListarDisponibles @carlos;
INSERT @r VALUES (N'4.6 la promocion reactivada se muestra de nuevo',
    CASE WHEN EXISTS (SELECT 1 FROM #disp WHERE id_promocion = @p2) THEN 1 ELSE 0 END);

DELETE #est; INSERT #est EXEC dbo.usp_Promociones_Reactivar @p1, @admin;
INSERT @r VALUES (N'4.7 quien ya canjeo la promocion no recibe "disponible de nuevo"',
    CASE WHEN NOT EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE USUARIOS_id_usuario = @u_carlos
                          AND mensaje = N'La promoción Smoke ruleta está disponible de nuevo') THEN 1 ELSE 0 END);

SET @err = 0;
BEGIN TRY UPDATE PROMOCIONES SET estado = 'Suspendida' WHERE id_promocion = @pb; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'4.8 la base impide una Suspendida sin motivo', CASE WHEN @err = 547 THEN 1 ELSE 0 END);

-- ---------------------------------------------------------------- fin
ROLLBACK;

SELECT n, CASE ok WHEN 1 THEN 'OK   ' ELSE 'FALLA' END AS resultado, prueba FROM @r ORDER BY n;
DECLARE @fallas INT = (SELECT COUNT(*) FROM @r WHERE ok = 0);
IF @fallas > 0
BEGIN
    SET @txt = CONCAT(N'Pruebas de humo correcciones y promociones: ', @fallas, N' falla(s).');
    THROW 59999, @txt, 1;
END
DECLARE @total INT = (SELECT COUNT(*) FROM @r);
PRINT CONCAT(N'Pruebas de humo correcciones y promociones: ', @total, N' OK.');
GO
