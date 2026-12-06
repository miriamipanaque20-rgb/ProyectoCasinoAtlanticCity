-- Reporte de clientes mas activos (RF05): clientes con visitas finalizadas en el periodo,
-- ordenados por visitas, puntos ganados (Acumulacion) y nombre. Filtros: segmento vigente
-- y juego (con juego, cuenta solo las visitas a ese juego y los puntos abonados por ellas).
-- Devuelve el gasto del periodo: el backend lo quita para quien no es Administrador.
-- Error 50921 si el periodo no es valido (la regla de 366 dias la valida el backend).
CREATE OR ALTER PROCEDURE dbo.usp_Reportes_ClientesActivos
    @desde       DATE,
    @hasta       DATE,
    @id_segmento INT = NULL,
    @id_juego    INT = NULL,
    @pagina      INT = 1,
    @tamano      INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @desde IS NULL OR @hasta IS NULL OR @desde > @hasta
        THROW 50921, N'La fecha inicial no puede ser posterior a la final', 1;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 5000 SET @tamano = 20;  -- hasta 5,000 para la descarga CSV
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
    DECLARE @inicio DATETIME = CAST(@desde AS DATETIME);
    DECLARE @fin DATETIME = DATEADD(DAY, 1, CAST(@hasta AS DATETIME));

    WITH vis AS (
        SELECT v.id_visita, v.CLIENTES_id_cliente, v.JUEGOS_id_juego, v.fecha_visita
        FROM VISITAS v
        WHERE v.estado = 'Finalizada' AND v.fecha_visita >= @inicio AND v.fecha_visita < @fin
          AND (@id_juego IS NULL OR v.JUEGOS_id_juego = @id_juego)
    ),
    base AS (
        SELECT c.id_cliente, c.nombres, c.apellidos, seg.id_segmento, seg.segmento,
               vi.visitas, ISNULL(pt.puntos, 0) AS puntos, ISNULL(co.gasto, 0) AS gasto,
               jg.id_juego, jg.juego
        FROM CLIENTES c
        CROSS APPLY (SELECT COUNT(*) AS visitas FROM vis v WHERE v.CLIENTES_id_cliente = c.id_cliente) vi
        OUTER APPLY (SELECT TOP 1 s.id_segmento, s.nombre AS segmento
                     FROM CLIENTE_SEGMENTO cs INNER JOIN SEGMENTOS s ON s.id_segmento = cs.SEGMENTOS_id_segmento
                     WHERE cs.CLIENTES_id_cliente = c.id_cliente
                       AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
                     ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC) seg
        OUTER APPLY (SELECT SUM(m.puntos) AS puntos FROM MOVIMIENTOS_PUNTOS m
                     WHERE m.CLIENTES_id_cliente = c.id_cliente AND m.tipo_movimiento = 'Acumulacion'
                       AND m.fecha >= @inicio AND m.fecha < @fin
                       AND (@id_juego IS NULL
                            OR m.VISITAS_id_visita IN (SELECT v.id_visita FROM vis v
                                                       WHERE v.CLIENTES_id_cliente = c.id_cliente))) pt
        OUTER APPLY (SELECT SUM(k.total) AS gasto FROM COMPROBANTES k
                     WHERE k.CLIENTES_id_cliente = c.id_cliente AND k.estado = 'Vigente'
                       AND k.fecha_emision BETWEEN @desde AND @hasta) co
        OUTER APPLY (SELECT TOP 1 j.id_juego, j.nombre AS juego
                     FROM vis v INNER JOIN JUEGOS j ON j.id_juego = v.JUEGOS_id_juego
                     WHERE v.CLIENTES_id_cliente = c.id_cliente
                     GROUP BY j.id_juego, j.nombre
                     ORDER BY COUNT(*) DESC, MAX(v.fecha_visita) DESC) jg
        WHERE vi.visitas > 0
          AND (@id_segmento IS NULL OR seg.id_segmento = @id_segmento)
    )
    SELECT ROW_NUMBER() OVER (ORDER BY visitas DESC, puntos DESC, apellidos, nombres, id_cliente) AS posicion,
           id_cliente, nombres, apellidos, id_segmento, segmento, visitas, puntos, id_juego, juego, gasto,
           COUNT(*) OVER () AS total
    FROM base
    ORDER BY posicion
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
