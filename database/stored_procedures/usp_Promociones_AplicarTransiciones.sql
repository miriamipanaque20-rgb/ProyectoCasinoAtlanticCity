-- Logica de las transiciones automaticas del ciclo de una promocion (Anexo 6.3). Idempotente.
--   Aprobada con fecha_inicio <= hoy (y vigente)  -> Activa, con aviso a los clientes de sus segmentos
--   Aprobada o Activa con fecha_fin < hoy          -> Finalizada
--   Activa sin cupos                               -> Agotada
-- Devuelve los conteos por parametros OUTPUT (sin conjunto de resultados) para poder llamarse
-- desde otros procedimientos. Los avisos son uno por cliente y promocion; si la promocion esta
-- dirigida a un juego, solo a los clientes con esa afinidad (H7). Una Suspendida no cambia (H4).
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_AplicarTransiciones
    @activadas   INT = NULL OUTPUT,
    @finalizadas INT = NULL OUTPUT,
    @agotadas    INT = NULL OUTPUT,
    @avisos      INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Promociones_AplicarTrans;

        DECLARE @ids TABLE (id_promocion INT PRIMARY KEY);
        UPDATE PROMOCIONES SET estado = 'Activa'
        OUTPUT inserted.id_promocion INTO @ids
        WHERE estado = 'Aprobada' AND fecha_inicio <= @hoy AND fecha_fin >= @hoy;
        SET @activadas = @@ROWCOUNT;

        UPDATE PROMOCIONES SET estado = 'Finalizada'
        WHERE estado IN ('Aprobada', 'Activa') AND fecha_fin < @hoy;
        SET @finalizadas = @@ROWCOUNT;

        UPDATE p SET estado = 'Agotada'
        FROM PROMOCIONES p
        WHERE p.estado = 'Activa'
          AND p.cupos <= (SELECT COUNT(*) FROM CANJES_PROMOCIONES c
                          WHERE c.PROMOCIONES_id_promocion = p.id_promocion AND c.estado = 'Completado');
        SET @agotadas = @@ROWCOUNT;

        -- Aviso a cada cliente cuyo segmento vigente esta asignado a una promocion recien activada
        INSERT INTO NOTIFICACIONES (mensaje, fecha, estado, USUARIOS_id_usuario, PROMOCIONES_id_promocion)
        SELECT LEFT(N'Tienes una nueva promoción: ' + p.nombre, 500), GETDATE(), 'No leida', c.USUARIOS_id_usuario,
               p.id_promocion
        FROM @ids a
        INNER JOIN PROMOCIONES p ON p.id_promocion = a.id_promocion
        INNER JOIN PROMOCION_SEGMENTO ps ON ps.PROMOCIONES_id_promocion = p.id_promocion
        CROSS JOIN CLIENTES c
        CROSS APPLY (SELECT TOP 1 cs.SEGMENTOS_id_segmento FROM CLIENTE_SEGMENTO cs
                     WHERE cs.CLIENTES_id_cliente = c.id_cliente
                       AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
                     ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC) v
        -- Afinidad de juego (spec `segmentacion-clientes`), solo si la promocion esta dirigida a un juego (H7)
        OUTER APPLY (SELECT TOP 1 vi.JUEGOS_id_juego AS id_juego FROM VISITAS vi
                     WHERE p.JUEGOS_id_juego IS NOT NULL
                       AND vi.CLIENTES_id_cliente = c.id_cliente AND vi.estado = 'Finalizada'
                       AND vi.JUEGOS_id_juego IS NOT NULL AND vi.fecha_visita >= DATEADD(DAY, -90, @hoy)
                     GROUP BY vi.JUEGOS_id_juego
                     ORDER BY COUNT(*) DESC, MAX(vi.fecha_visita) DESC, vi.JUEGOS_id_juego) af
        WHERE v.SEGMENTOS_id_segmento = ps.SEGMENTOS_id_segmento
          AND (p.JUEGOS_id_juego IS NULL OR p.JUEGOS_id_juego = af.id_juego)
          AND NOT EXISTS (SELECT 1 FROM NOTIFICACIONES n
                          WHERE n.USUARIOS_id_usuario = c.USUARIOS_id_usuario AND n.PROMOCIONES_id_promocion = p.id_promocion);
        SET @avisos = @@ROWCOUNT;

        IF @tc = 0 COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Promociones_AplicarTrans;
        THROW;
    END CATCH
END
GO
