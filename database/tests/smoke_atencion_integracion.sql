-- =====================================================================
-- smoke_atencion_integracion.sql
-- Pruebas de humo del cambio OpenSpec `atencion-e-integracion` (H8, H9, H11, H12, H16):
-- avisos de casos, comentarios, reapertura, comprobantes por DNI, tamano de los reportes
-- y periodo de gracia de la segmentacion. Todo dentro de una transaccion que se deshace al final.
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
DECLARE @emp INT = (SELECT id_empleado FROM EMPLEADOS WHERE codigo_empleado = 'EMP002');

-- ================================================================ H8 y H9: casos
-- Se usa un caso existente de Carlos, devuelto a Pendiente (registrar uno nuevo consumiria la secuencia
-- de numeros de caso, que no se deshace con el ROLLBACK)
DECLARE @id INT = (SELECT TOP 1 id_incidencia FROM INCIDENCIAS WHERE CLIENTES_id_cliente = @carlos ORDER BY id_incidencia);
DECLARE @num VARCHAR(20) = (SELECT numero_caso FROM INCIDENCIAS WHERE id_incidencia = @id);
UPDATE INCIDENCIAS SET estado = 'Pendiente', fecha_cierre = NULL WHERE id_incidencia = @id;
DELETE FROM HISTORIAL_INCIDENCIAS WHERE INCIDENCIAS_id_incidencia = @id;
DELETE FROM NOTIFICACIONES WHERE INCIDENCIAS_id_incidencia = @id;

EXEC dbo.usp_Incidencias_Comentar @id, N'Adjunto el ticket 000123', @carlos, NULL;
INSERT @r VALUES (N'9.1 el cliente comenta su caso: queda en el historial como comentario del cliente y sin cambiar el estado',
    CASE WHEN EXISTS (SELECT 1 FROM HISTORIAL_INCIDENCIAS WHERE INCIDENCIAS_id_incidencia = @id AND tipo = 'Comentario'
                      AND CLIENTES_id_cliente = @carlos AND comentario = N'Adjunto el ticket 000123'
                      AND estado_anterior = 'Pendiente' AND estado_nuevo = 'Pendiente')
          AND (SELECT estado FROM INCIDENCIAS WHERE id_incidencia = @id) = 'Pendiente' THEN 1 ELSE 0 END);
INSERT @r VALUES (N'8.2 el comentario del propio cliente no le genera aviso',
    CASE WHEN NOT EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE INCIDENCIAS_id_incidencia = @id) THEN 1 ELSE 0 END);

SET @err = 0; BEGIN TRY EXEC dbo.usp_Incidencias_Comentar @id, N'Ajeno', @maria, NULL; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'9.1 un cliente no comenta el caso de otro (50308)', CASE WHEN @err = 50308 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Incidencias_Comentar @id, N'   ', @carlos, NULL; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'9.1 un comentario vacio se rechaza (50316)', CASE WHEN @err = 50316 THEN 1 ELSE 0 END);

EXEC dbo.usp_Incidencias_Comentar @id, N'Estamos revisando tus visitas', NULL, @emp;
INSERT @r VALUES (N'8.1 el comentario de Servicio al Cliente avisa al cliente con vinculo al caso',
    CASE WHEN EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE USUARIOS_id_usuario = @u_carlos AND INCIDENCIAS_id_incidencia = @id
                      AND mensaje = N'Servicio al Cliente comentó tu caso ' + @num AND estado = 'No leida') THEN 1 ELSE 0 END);

EXEC dbo.usp_Incidencias_CambiarEstado @id, N'En proceso', @emp, NULL, N'Lo reviso';
INSERT @r VALUES (N'8.1 pasar a En proceso avisa al cliente',
    CASE WHEN EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE INCIDENCIAS_id_incidencia = @id
                      AND mensaje = N'Tu caso ' + @num + N' está En proceso') THEN 1 ELSE 0 END);
EXEC dbo.usp_Incidencias_CambiarEstado @id, N'Resuelta', @emp, N'Se abonaron los 50 puntos', NULL;
INSERT @r VALUES (N'8.1 resolver avisa al cliente para que revise la respuesta',
    CASE WHEN EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE INCIDENCIAS_id_incidencia = @id
                      AND mensaje = N'Tu caso ' + @num + N' se resolvió. Revisa la respuesta') THEN 1 ELSE 0 END);

CREATE TABLE #noti (id_notificacion INT, mensaje VARCHAR(500), fecha DATETIME, estado VARCHAR(20), id_promocion INT, total INT,
                    id_incidencia INT);
INSERT #noti EXEC dbo.usp_Notificaciones_ListarPorUsuario @u_carlos;
INSERT @r SELECT N'8.3 la lista de avisos trae el vinculo al caso',
    CASE WHEN COUNT(*) = 3 THEN 1 ELSE 0 END FROM #noti WHERE id_incidencia = @id;

SET @err = 0; BEGIN TRY EXEC dbo.usp_Incidencias_Comentar @id, N'Gracias', @carlos, NULL; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'9.1 un caso resuelto no admite comentarios (50317)', CASE WHEN @err = 50317 THEN 1 ELSE 0 END);

CREATE TABLE #hist (id_historial INT, estado_anterior VARCHAR(20), estado_nuevo VARCHAR(20), comentario VARCHAR(500),
                    fecha_cambio DATETIME, empleado VARCHAR(200), tipo VARCHAR(20), es_cliente BIT, cliente VARCHAR(200));
INSERT #hist EXEC dbo.usp_Incidencias_ObtenerHistorial @id;
INSERT @r SELECT N'9.3 el historial mezcla comentarios y cambios en orden, con su autor',
    CASE WHEN SUM(CASE WHEN tipo = 'Comentario' AND es_cliente = 1 AND cliente LIKE N'Carlos%' THEN 1 ELSE 0 END) = 1
          AND SUM(CASE WHEN tipo = 'Comentario' AND es_cliente = 0 AND empleado IS NOT NULL THEN 1 ELSE 0 END) = 1
          AND SUM(CASE WHEN tipo = 'Estado' AND estado_nuevo = 'Resuelta' THEN 1 ELSE 0 END) = 1 THEN 1 ELSE 0 END
    FROM #hist;

-- Reapertura
SET @err = 0; BEGIN TRY EXEC dbo.usp_Incidencias_Reabrir @id, @maria, N'No es mio'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'9.2 un cliente no reabre el caso de otro (50308)', CASE WHEN @err = 50308 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Incidencias_Reabrir @id, @carlos, N''; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'9.2 reabrir sin motivo se rechaza (50320)', CASE WHEN @err = 50320 THEN 1 ELSE 0 END);

UPDATE INCIDENCIAS SET fecha_cierre = DATEADD(DAY, -20, GETDATE()) WHERE id_incidencia = @id;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Incidencias_Reabrir @id, @carlos, N'Volvio a pasar'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'9.2 pasados 15 dias del cierre ya no se reabre (50318)', CASE WHEN @err = 50318 THEN 1 ELSE 0 END);

UPDATE INCIDENCIAS SET fecha_cierre = DATEADD(DAY, -3, GETDATE()) WHERE id_incidencia = @id;
EXEC dbo.usp_Incidencias_Reabrir @id, @carlos, N'El problema volvio a ocurrir';
INSERT @r SELECT N'9.2 reabrir a tiempo: vuelve a Pendiente, sin fecha de cierre, con la solucion anterior y su responsable',
    CASE WHEN estado = 'Pendiente' AND fecha_cierre IS NULL AND respuesta_solucion = N'Se abonaron los 50 puntos'
              AND EMPLEADOS_id_empleado = @emp THEN 1 ELSE 0 END FROM INCIDENCIAS WHERE id_incidencia = @id;
INSERT @r VALUES (N'9.2 la reapertura queda en el historial con el motivo y el cliente como autor',
    CASE WHEN EXISTS (SELECT 1 FROM HISTORIAL_INCIDENCIAS WHERE INCIDENCIAS_id_incidencia = @id AND tipo = 'Estado'
                      AND estado_anterior = 'Resuelta' AND estado_nuevo = 'Pendiente' AND CLIENTES_id_cliente = @carlos
                      AND comentario = N'El problema volvio a ocurrir') THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Incidencias_Reabrir @id, @carlos, N'Otra vez'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'9.2 solo se reabren casos resueltos (50319)', CASE WHEN @err = 50319 THEN 1 ELSE 0 END);
EXEC dbo.usp_Incidencias_CambiarEstado @id, N'Resuelta', @emp, N'Se corrigio la visita', NULL;
INSERT @r SELECT N'9.2 el caso reabierto se puede volver a resolver',
    CASE WHEN estado = 'Resuelta' AND respuesta_solucion = N'Se corrigio la visita' THEN 1 ELSE 0 END
    FROM INCIDENCIAS WHERE id_incidencia = @id;

SET @err = 0;
BEGIN TRY INSERT INTO HISTORIAL_INCIDENCIAS (INCIDENCIAS_id_incidencia, estado_nuevo, fecha_cambio, tipo) VALUES (@id, 'Resuelta', GETDATE(), 'Comentario'); END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'9.4 la base impide un comentario sin texto', CASE WHEN @err = 547 THEN 1 ELSE 0 END);

-- ================================================================ H11: comprobantes por DNI
CREATE TABLE #reg (id_comprobante INT, puntos INT, saldo INT);
INSERT #reg EXEC dbo.usp_Comprobantes_RegistrarPorDni '74125896', N'Boleta', N'B010-000045', @hoy, 120;
INSERT @r SELECT N'11.1 un comprobante por DNI se registra para el cliente y abona sus puntos',
    CASE WHEN r.puntos = 12 AND k.CLIENTES_id_cliente = @carlos THEN 1 ELSE 0 END
    FROM #reg r INNER JOIN COMPROBANTES k ON k.id_comprobante = r.id_comprobante;
SET @err = 0; SET @msg = NULL;
BEGIN TRY EXEC dbo.usp_Comprobantes_RegistrarPorDni '00000000', N'Boleta', N'B010-000046', @hoy, 120; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
INSERT @r VALUES (N'11.1 un DNI sin cliente se rechaza (50106)', CASE WHEN @err = 50106 AND @msg = N'No hay un cliente con ese DNI' THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_RegistrarPorDni '72845963', N'Boleta', N'B010-000045', @hoy, 50; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'11.1 un comprobante repetido se rechaza con la regla de siempre (50901)', CASE WHEN @err = 50901 THEN 1 ELSE 0 END);

-- ================================================================ H12: tamano de pagina para la descarga
CREATE TABLE #rp (id_promocion INT, codigo VARCHAR(20), nombre VARCHAR(100), estado VARCHAR(20), fecha_inicio DATE, fecha_fin DATE,
                  puntos_requeridos INT, cupos INT, segmentos NVARCHAR(200), canjes_periodo INT, puntos_canjeados INT,
                  cupos_usados INT, porcentaje_uso DECIMAL(6, 1), total INT);
DECLARE @hace2 DATE = DATEADD(YEAR, -2, @hoy);
INSERT #rp EXEC dbo.usp_Reportes_Promociones @hace2, @hoy, NULL, NULL, 1, 5000;
INSERT @r SELECT N'12.1 el reporte de promociones acepta 5,000 filas por pagina (todas en una)',
    CASE WHEN COUNT(*) = MAX(total) THEN 1 ELSE 0 END FROM #rp;

-- ================================================================ H16: periodo de gracia
DECLARE @vip INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'VIP');
DECLARE @bronce INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Bronce');
DECLARE @plata INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Plata');
CREATE TABLE #rec (id_ejecucion INT, clientes_evaluados INT, cambios INT);
-- Maria calcula Plata. Se la pone en VIP desde hace 10 dias.
DELETE FROM CLIENTE_SEGMENTO WHERE CLIENTES_id_cliente = @maria;
INSERT INTO CLIENTE_SEGMENTO (fecha_inicio, fecha_fin, CLIENTES_id_cliente, SEGMENTOS_id_segmento)
VALUES (DATEADD(DAY, -10, @hoy), NULL, @maria, @vip);
INSERT #rec EXEC dbo.usp_Segmentacion_Recalcular 'Manual', NULL;
INSERT @r SELECT N'16.1 dentro de los 30 dias no baja de nivel (sigue VIP)',
    CASE WHEN COUNT(*) = 1 AND MAX(SEGMENTOS_id_segmento) = @vip THEN 1 ELSE 0 END
    FROM CLIENTE_SEGMENTO WHERE CLIENTES_id_cliente = @maria;
UPDATE CLIENTE_SEGMENTO SET fecha_inicio = DATEADD(DAY, -45, @hoy) WHERE CLIENTES_id_cliente = @maria;
INSERT #rec EXEC dbo.usp_Segmentacion_Recalcular 'Manual', NULL;
INSERT @r SELECT N'16.2 despues de 30 dias baja a Plata desde hoy y el VIP queda cerrado',
    CASE WHEN SUM(CASE WHEN SEGMENTOS_id_segmento = @plata AND fecha_inicio = @hoy AND fecha_fin IS NULL THEN 1 ELSE 0 END) = 1
          AND SUM(CASE WHEN SEGMENTOS_id_segmento = @vip AND fecha_fin = DATEADD(DAY, -1, @hoy) THEN 1 ELSE 0 END) = 1
         THEN 1 ELSE 0 END
    FROM CLIENTE_SEGMENTO WHERE CLIENTES_id_cliente = @maria;
-- Subida inmediata: en Bronce desde ayer, calcula Plata
DELETE FROM CLIENTE_SEGMENTO WHERE CLIENTES_id_cliente = @maria;
INSERT INTO CLIENTE_SEGMENTO (fecha_inicio, fecha_fin, CLIENTES_id_cliente, SEGMENTOS_id_segmento)
VALUES (DATEADD(DAY, -1, @hoy), NULL, @maria, @bronce);
INSERT #rec EXEC dbo.usp_Segmentacion_Recalcular 'Manual', NULL;
INSERT @r SELECT N'16.3 subir de nivel es inmediato aunque el vigente sea de ayer',
    CASE WHEN SUM(CASE WHEN SEGMENTOS_id_segmento = @plata AND fecha_fin IS NULL THEN 1 ELSE 0 END) = 1 THEN 1 ELSE 0 END
    FROM CLIENTE_SEGMENTO WHERE CLIENTES_id_cliente = @maria;

-- ---------------------------------------------------------------- fin
ROLLBACK;

SELECT n, CASE ok WHEN 1 THEN 'OK   ' ELSE 'FALLA' END AS resultado, prueba FROM @r ORDER BY n;
DECLARE @fallas INT = (SELECT COUNT(*) FROM @r WHERE ok = 0);
IF @fallas > 0
BEGIN
    SET @txt = CONCAT(N'Pruebas de humo atencion e integracion: ', @fallas, N' falla(s).');
    THROW 59999, @txt, 1;
END
DECLARE @total INT = (SELECT COUNT(*) FROM @r);
PRINT CONCAT(N'Pruebas de humo atencion e integracion: ', @total, N' OK.');
GO
