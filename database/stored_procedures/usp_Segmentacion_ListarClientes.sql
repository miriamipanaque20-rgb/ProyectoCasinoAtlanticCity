-- Clientes por segmento vigente con visitas y gasto de los ultimos 90 dias y su afinidad
-- de juego (juego con mas visitas en 90 dias; en empate, el de la visita mas reciente).
-- Filtros opcionales: segmento y juego de afinidad. Paginado.
-- Devuelve el gasto: el backend lo quita para quien no es Administrador (Anexo 6.6).
CREATE OR ALTER PROCEDURE dbo.usp_Segmentacion_ListarClientes
    @id_segmento INT = NULL,
    @id_juego    INT = NULL,
    @pagina      INT = 1,
    @tamano      INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
    DECLARE @desde DATE = DATEADD(DAY, -90, @hoy);

    WITH base AS (
        SELECT
            c.id_cliente, c.nombres, c.apellidos,
            seg.id_segmento, seg.segmento, seg.fecha_inicio AS segmento_desde,
            ISNULL(vi.visitas, 0) AS visitas_90,
            ISNULL(co.gasto, 0) AS gasto_90,
            af.id_juego AS id_juego_afinidad, af.juego AS afinidad
        FROM CLIENTES c
        CROSS APPLY (SELECT TOP 1 s.id_segmento, s.nombre AS segmento, cs.fecha_inicio
                     FROM CLIENTE_SEGMENTO cs INNER JOIN SEGMENTOS s ON s.id_segmento = cs.SEGMENTOS_id_segmento
                     WHERE cs.CLIENTES_id_cliente = c.id_cliente
                       AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
                     ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC) seg
        OUTER APPLY (SELECT COUNT(*) AS visitas FROM VISITAS v
                     WHERE v.CLIENTES_id_cliente = c.id_cliente AND v.estado = 'Finalizada'
                       AND v.fecha_visita >= @desde) vi
        OUTER APPLY (SELECT SUM(k.total) AS gasto FROM COMPROBANTES k
                     WHERE k.CLIENTES_id_cliente = c.id_cliente AND k.estado = 'Vigente'
                       AND k.fecha_emision >= @desde) co
        OUTER APPLY (SELECT TOP 1 j.id_juego, j.nombre AS juego
                     FROM VISITAS v INNER JOIN JUEGOS j ON j.id_juego = v.JUEGOS_id_juego
                     WHERE v.CLIENTES_id_cliente = c.id_cliente AND v.estado = 'Finalizada'
                       AND v.fecha_visita >= @desde
                     GROUP BY j.id_juego, j.nombre
                     ORDER BY COUNT(*) DESC, MAX(v.fecha_visita) DESC, j.id_juego) af
    )
    SELECT id_cliente, nombres, apellidos, id_segmento, segmento, segmento_desde, visitas_90, gasto_90,
           id_juego_afinidad, afinidad, COUNT(*) OVER () AS total
    FROM base
    WHERE (@id_segmento IS NULL OR id_segmento = @id_segmento)
      AND (@id_juego IS NULL OR id_juego_afinidad = @id_juego)
    ORDER BY visitas_90 DESC, apellidos, nombres, id_cliente
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
