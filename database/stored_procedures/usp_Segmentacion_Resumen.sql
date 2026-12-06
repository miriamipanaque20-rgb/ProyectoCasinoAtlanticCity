-- Cantidad de clientes por segmento vigente (de mayor a menor nivel).
CREATE OR ALTER PROCEDURE dbo.usp_Segmentacion_Resumen
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
    SELECT s.id_segmento, s.nombre AS segmento, COUNT(v.id_cliente) AS clientes
    FROM SEGMENTOS s
    LEFT JOIN (
        SELECT c.id_cliente, seg.SEGMENTOS_id_segmento
        FROM CLIENTES c
        CROSS APPLY (SELECT TOP 1 cs.SEGMENTOS_id_segmento FROM CLIENTE_SEGMENTO cs
                     WHERE cs.CLIENTES_id_cliente = c.id_cliente
                       AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
                     ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC) seg
    ) v ON v.SEGMENTOS_id_segmento = s.id_segmento
    GROUP BY s.id_segmento, s.nombre
    ORDER BY CASE s.nombre WHEN 'VIP' THEN 1 WHEN 'Oro' THEN 2 WHEN 'Plata' THEN 3 WHEN 'Bronce' THEN 4 ELSE 5 END;
END
GO
