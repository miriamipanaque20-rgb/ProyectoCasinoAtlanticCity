-- Reporte de desempeno de promociones (RF05): promociones cuya vigencia se cruza con el
-- periodo, con canjes y puntos canjeados dentro del periodo y uso total de cupos.
-- Filtros: estado y nivel asignado. Ordenado por canjes del periodo y fecha de inicio.
-- Los puntos requeridos solo se editan en Borrador, por eso puntos = canjes * puntos_requeridos.
-- Error 50922 si el periodo no es valido (la regla de 366 dias la valida el backend).
CREATE OR ALTER PROCEDURE dbo.usp_Reportes_Promociones
    @desde       DATE,
    @hasta       DATE,
    @estado      VARCHAR(20) = NULL,
    @id_segmento INT = NULL,
    @pagina      INT = 1,
    @tamano      INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @desde IS NULL OR @hasta IS NULL OR @desde > @hasta
        THROW 50922, N'La fecha inicial no puede ser posterior a la final', 1;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 5000 SET @tamano = 20;  -- hasta 5,000 para la descarga CSV
    SET @estado = NULLIF(LTRIM(RTRIM(@estado)), '');
    DECLARE @inicio DATETIME = CAST(@desde AS DATETIME);
    DECLARE @fin DATETIME = DATEADD(DAY, 1, CAST(@hasta AS DATETIME));

    SELECT
        p.id_promocion, p.codigo, p.nombre, p.estado, p.fecha_inicio, p.fecha_fin,
        p.puntos_requeridos, p.cupos,
        STUFF((SELECT N', ' + s.nombre FROM PROMOCION_SEGMENTO ps
               INNER JOIN SEGMENTOS s ON s.id_segmento = ps.SEGMENTOS_id_segmento
               WHERE ps.PROMOCIONES_id_promocion = p.id_promocion ORDER BY s.id_segmento
               FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(200)'), 1, 2, N'') AS segmentos,
        ISNULL(cp.canjes, 0) AS canjes_periodo,
        ISNULL(cp.canjes, 0) * p.puntos_requeridos AS puntos_canjeados,
        ISNULL(ct.canjes, 0) AS cupos_usados,
        CAST(CASE WHEN p.cupos > 0 THEN 100.0 * ISNULL(ct.canjes, 0) / p.cupos ELSE 0 END AS DECIMAL(5, 1)) AS porcentaje_uso,
        COUNT(*) OVER () AS total
    FROM PROMOCIONES p
    OUTER APPLY (SELECT COUNT(*) AS canjes FROM CANJES_PROMOCIONES c
                 WHERE c.PROMOCIONES_id_promocion = p.id_promocion AND c.estado = 'Completado'
                   AND c.fecha_canje >= @inicio AND c.fecha_canje < @fin) cp
    OUTER APPLY (SELECT COUNT(*) AS canjes FROM CANJES_PROMOCIONES c
                 WHERE c.PROMOCIONES_id_promocion = p.id_promocion AND c.estado = 'Completado') ct
    WHERE p.fecha_inicio <= @hasta AND p.fecha_fin >= @desde
      AND (@estado IS NULL OR p.estado = @estado)
      AND (@id_segmento IS NULL OR EXISTS (SELECT 1 FROM PROMOCION_SEGMENTO ps
                                           WHERE ps.PROMOCIONES_id_promocion = p.id_promocion
                                             AND ps.SEGMENTOS_id_segmento = @id_segmento))
    ORDER BY canjes_periodo DESC, p.fecha_inicio DESC, p.id_promocion DESC
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
