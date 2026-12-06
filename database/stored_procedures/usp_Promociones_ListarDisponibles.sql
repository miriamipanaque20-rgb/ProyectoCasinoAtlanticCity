-- Promociones disponibles para un cliente (solo consulta en la fase 1):
-- estado Activa, vigentes hoy y asignadas a su segmento vigente.
-- cupos_disponibles = cupos - canjes registrados.
-- puntos_faltantes  = puntos que le faltan al cliente (0 si le alcanza).
-- ya_canjeada       = 1 si el cliente ya la canjeo (fase 2).
-- Si la promocion esta dirigida a un juego, solo aparece si es la afinidad de juego del cliente (H7).
-- Incluye el consumo al que se aplica, el tope y el juego (H5 y H7).
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_ListarDisponibles
    @id_cliente INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);

    DECLARE @id_segmento INT = (
        SELECT TOP 1 cs.SEGMENTOS_id_segmento
        FROM CLIENTE_SEGMENTO cs
        WHERE cs.CLIENTES_id_cliente = @id_cliente
          AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
        ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC);

    -- Afinidad de juego (spec `segmentacion-clientes`): juego con mas visitas finalizadas en 90 dias;
    -- en empate, el de la visita mas reciente.
    DECLARE @id_juego_afinidad INT = (
        SELECT TOP 1 v.JUEGOS_id_juego FROM VISITAS v
        WHERE v.CLIENTES_id_cliente = @id_cliente AND v.estado = 'Finalizada' AND v.JUEGOS_id_juego IS NOT NULL
          AND v.fecha_visita >= DATEADD(DAY, -90, @hoy)
        GROUP BY v.JUEGOS_id_juego
        ORDER BY COUNT(*) DESC, MAX(v.fecha_visita) DESC, v.JUEGOS_id_juego);

    DECLARE @saldo INT = (SELECT ISNULL(SUM(puntos), 0) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @id_cliente);

    SELECT
        p.id_promocion, p.codigo, p.nombre, p.descripcion, p.descuento,
        p.puntos_requeridos, p.fecha_inicio, p.fecha_fin,
        p.cupos - ISNULL(cj.canjes, 0) AS cupos_disponibles,
        CASE WHEN p.puntos_requeridos > @saldo THEN p.puntos_requeridos - @saldo ELSE 0 END AS puntos_faltantes,
        CAST(CASE WHEN EXISTS (SELECT 1 FROM CANJES_PROMOCIONES c2 WHERE c2.PROMOCIONES_id_promocion = p.id_promocion
                                 AND c2.CLIENTES_id_cliente = @id_cliente AND c2.estado = 'Completado')
                  THEN 1 ELSE 0 END AS BIT) AS ya_canjeada,
        p.aplica_a, p.tope_descuento, j.nombre AS juego
    FROM PROMOCIONES p
    LEFT JOIN JUEGOS j ON j.id_juego = p.JUEGOS_id_juego
    INNER JOIN PROMOCION_SEGMENTO ps ON ps.PROMOCIONES_id_promocion = p.id_promocion
    OUTER APPLY (SELECT COUNT(*) AS canjes FROM CANJES_PROMOCIONES c WHERE c.PROMOCIONES_id_promocion = p.id_promocion) cj
    WHERE ps.SEGMENTOS_id_segmento = @id_segmento
      AND p.estado = 'Activa'
      AND @hoy BETWEEN p.fecha_inicio AND p.fecha_fin
      AND (p.JUEGOS_id_juego IS NULL OR p.JUEGOS_id_juego = @id_juego_afinidad)
    ORDER BY p.fecha_fin, p.nombre;
END
GO
