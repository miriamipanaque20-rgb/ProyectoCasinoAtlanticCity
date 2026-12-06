-- Promociones para el CSV de exportacion (Anexo 6.5), con sus segmentos separados por "|".
CREATE OR ALTER PROCEDURE dbo.usp_Exportacion_Promociones
AS
BEGIN
    SET NOCOUNT ON;

    SELECT p.codigo, p.nombre, p.estado, p.descuento, p.puntos_requeridos, p.cupos,
           p.cupos - ISNULL(cj.canjes, 0) AS cupos_disponibles, p.fecha_inicio, p.fecha_fin,
           ISNULL(STUFF((SELECT N'|' + s.nombre FROM PROMOCION_SEGMENTO ps
                         INNER JOIN SEGMENTOS s ON s.id_segmento = ps.SEGMENTOS_id_segmento
                         WHERE ps.PROMOCIONES_id_promocion = p.id_promocion ORDER BY s.id_segmento
                         FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(200)'), 1, 1, N''), N'') AS segmentos
    FROM PROMOCIONES p
    OUTER APPLY (SELECT COUNT(*) AS canjes FROM CANJES_PROMOCIONES c
                 WHERE c.PROMOCIONES_id_promocion = p.id_promocion AND c.estado = 'Completado') cj
    ORDER BY p.fecha_inicio DESC, p.codigo;
END
GO
