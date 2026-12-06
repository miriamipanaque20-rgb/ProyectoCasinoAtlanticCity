-- Recalcula el segmento de todos los clientes (RF02, Anexo 6.1).
-- Se asigna el segmento mas alto en el que el cliente cumpla AL MENOS UNO de los
-- criterios, contando visitas finalizadas y gasto en comprobantes vigentes (no anulados) de los ultimos 90 dias.
-- Si el segmento cambia: se cierra el vigente (fecha_fin = ayer) y se abre el nuevo desde
-- hoy; si el vigente se abrio hoy, se reemplaza su segmento. Registra la ejecucion.
-- Subir es inmediato; bajar solo si el segmento vigente lleva al menos 30 dias (H16).
-- @origen: 'Automatico' (tarea diaria) o 'Manual' (Marketing / Administrador).
CREATE OR ALTER PROCEDURE dbo.usp_Segmentacion_Recalcular
    @origen     VARCHAR(20),
    @id_usuario INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- Umbrales del Anexo 6.1 (visitas / gasto en soles, ultimos 90 dias)
    DECLARE @VIP_VISITAS INT = 24,   @VIP_GASTO DECIMAL(12, 2) = 20000;
    DECLARE @ORO_VISITAS INT = 12,   @ORO_GASTO DECIMAL(12, 2) = 8000;
    DECLARE @PLATA_VISITAS INT = 4,  @PLATA_GASTO DECIMAL(12, 2) = 2000;
    DECLARE @DIAS INT = 90;
    DECLARE @DIAS_GRACIA INT = 30;                      -- dias minimos en un segmento antes de bajar
    DECLARE @ORDEN VARCHAR(40) = '|Bronce|Plata|Oro|VIP|';  -- de menor a mayor
    DECLARE @tc INT = @@TRANCOUNT;

    IF @origen IS NULL OR @origen NOT IN ('Automatico', 'Manual')
        THROW 50801, N'Origen de recálculo no válido', 1;

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Segmentacion_Recalcular;

        -- Un solo recalculo a la vez
        EXEC sp_getapplock @Resource = 'segmentacion', @LockMode = 'Exclusive', @LockOwner = 'Transaction';

        DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
        DECLARE @desde DATE = DATEADD(DAY, -@DIAS, @hoy);

        DECLARE @calculado TABLE (id_cliente INT PRIMARY KEY, id_segmento INT NOT NULL);
        INSERT INTO @calculado (id_cliente, id_segmento)
        SELECT c.id_cliente, s.id_segmento
        FROM CLIENTES c
        OUTER APPLY (SELECT COUNT(*) AS visitas FROM VISITAS v
                     WHERE v.CLIENTES_id_cliente = c.id_cliente AND v.estado = 'Finalizada'
                       AND v.fecha_visita >= @desde) vi
        OUTER APPLY (SELECT ISNULL(SUM(k.total), 0) AS gasto FROM COMPROBANTES k
                     WHERE k.CLIENTES_id_cliente = c.id_cliente AND k.estado = 'Vigente'
                       AND k.fecha_emision >= @desde) co
        CROSS APPLY (SELECT CASE
                         WHEN vi.visitas >= @VIP_VISITAS OR co.gasto >= @VIP_GASTO THEN 'VIP'
                         WHEN vi.visitas >= @ORO_VISITAS OR co.gasto >= @ORO_GASTO THEN 'Oro'
                         WHEN vi.visitas >= @PLATA_VISITAS OR co.gasto >= @PLATA_GASTO THEN 'Plata'
                         ELSE 'Bronce' END AS nombre) n
        INNER JOIN SEGMENTOS s ON s.nombre = n.nombre;

        -- Segmento vigente de cada cliente
        DECLARE @vigente TABLE (id_cliente INT PRIMARY KEY, id_cliente_segmento INT, id_segmento INT, fecha_inicio DATE);
        INSERT INTO @vigente
        SELECT c.id_cliente, v.id_cliente_segmento, v.SEGMENTOS_id_segmento, v.fecha_inicio
        FROM CLIENTES c
        OUTER APPLY (SELECT TOP 1 cs.id_cliente_segmento, cs.SEGMENTOS_id_segmento, cs.fecha_inicio
                     FROM CLIENTE_SEGMENTO cs WITH (UPDLOCK)
                     WHERE cs.CLIENTES_id_cliente = c.id_cliente
                       AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
                     ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC) v;

        DECLARE @cambios TABLE (id_cliente INT PRIMARY KEY, id_cliente_segmento INT, fecha_inicio DATE, nuevo INT);
        INSERT INTO @cambios
        SELECT k.id_cliente, v.id_cliente_segmento, v.fecha_inicio, k.id_segmento
        FROM @calculado k
        INNER JOIN @vigente v ON v.id_cliente = k.id_cliente
        INNER JOIN SEGMENTOS sn ON sn.id_segmento = k.id_segmento
        LEFT JOIN SEGMENTOS sv ON sv.id_segmento = v.id_segmento
        WHERE (v.id_segmento IS NULL OR v.id_segmento <> k.id_segmento)
          -- Periodo de gracia (H16): una baja solo procede si el segmento vigente lleva 30 dias o mas
          AND NOT (v.id_segmento IS NOT NULL
                   AND CHARINDEX('|' + sn.nombre + '|', @ORDEN) < CHARINDEX('|' + sv.nombre + '|', @ORDEN)
                   AND DATEDIFF(DAY, v.fecha_inicio, @hoy) < @DIAS_GRACIA);

        -- Vigente abierto hoy: se reemplaza el segmento (no se deja un periodo con fin anterior al inicio)
        UPDATE cs SET SEGMENTOS_id_segmento = x.nuevo
        FROM CLIENTE_SEGMENTO cs INNER JOIN @cambios x ON x.id_cliente_segmento = cs.id_cliente_segmento
        WHERE x.fecha_inicio = @hoy;

        -- Vigente abierto antes de hoy: se cierra ayer y se abre el nuevo desde hoy
        UPDATE cs SET fecha_fin = DATEADD(DAY, -1, @hoy)
        FROM CLIENTE_SEGMENTO cs INNER JOIN @cambios x ON x.id_cliente_segmento = cs.id_cliente_segmento
        WHERE x.fecha_inicio < @hoy;

        INSERT INTO CLIENTE_SEGMENTO (fecha_inicio, fecha_fin, CLIENTES_id_cliente, SEGMENTOS_id_segmento)
        SELECT @hoy, NULL, x.id_cliente, x.nuevo
        FROM @cambios x
        WHERE x.id_cliente_segmento IS NULL OR x.fecha_inicio < @hoy;

        DECLARE @evaluados INT = (SELECT COUNT(*) FROM @calculado);
        DECLARE @num_cambios INT = (SELECT COUNT(*) FROM @cambios);

        INSERT INTO SEGMENTACION_EJECUCIONES (fecha, origen, USUARIOS_id_usuario, clientes_evaluados, cambios)
        VALUES (GETDATE(), @origen, @id_usuario, @evaluados, @num_cambios);
        DECLARE @id_ejecucion INT = SCOPE_IDENTITY();

        IF @tc = 0 COMMIT;
        SELECT @id_ejecucion AS id_ejecucion, @evaluados AS clientes_evaluados, @num_cambios AS cambios;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Segmentacion_Recalcular;
        THROW;
    END CATCH
END
GO
