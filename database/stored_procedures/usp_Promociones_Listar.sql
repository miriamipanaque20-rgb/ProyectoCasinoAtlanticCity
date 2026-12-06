-- Promociones para Marketing y el Administrador, filtrables por estado, paginadas.
-- Incluye segmentos, cupos disponibles, canjes, autor, la ultima observacion de revision,
-- alcance, tope, juego y el motivo de suspension.
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_Listar
    @estado VARCHAR(20) = NULL,
    @pagina INT = 1,
    @tamano INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;
    SET @estado = NULLIF(LTRIM(RTRIM(@estado)), '');

    SELECT
        p.id_promocion, p.codigo, p.nombre, p.descuento, p.puntos_requeridos, p.cupos,
        p.cupos - ISNULL(cj.canjes, 0) AS cupos_disponibles, ISNULL(cj.canjes, 0) AS canjes,
        p.fecha_inicio, p.fecha_fin, p.estado,
        e.nombres + N' ' + e.apellidos AS autor,
        STUFF((SELECT N', ' + s.nombre FROM PROMOCION_SEGMENTO ps INNER JOIN SEGMENTOS s ON s.id_segmento = ps.SEGMENTOS_id_segmento
               WHERE ps.PROMOCIONES_id_promocion = p.id_promocion ORDER BY s.id_segmento
               FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(200)'), 1, 2, N'') AS segmentos,
        p.observacion_revision, p.fecha_aprobacion,
        COUNT(*) OVER () AS total,
        p.aplica_a, p.tope_descuento, p.JUEGOS_id_juego AS id_juego, j.nombre AS juego,
        p.motivo_suspension, p.fecha_suspension
    FROM PROMOCIONES p
    LEFT JOIN EMPLEADOS e ON e.id_empleado = p.EMPLEADOS_id_autor
    LEFT JOIN JUEGOS j ON j.id_juego = p.JUEGOS_id_juego
    OUTER APPLY (SELECT COUNT(*) AS canjes FROM CANJES_PROMOCIONES c
                 WHERE c.PROMOCIONES_id_promocion = p.id_promocion AND c.estado = 'Completado') cj
    WHERE @estado IS NULL OR p.estado = @estado
    ORDER BY CASE p.estado WHEN 'Borrador' THEN 1 WHEN 'Aprobada' THEN 2 WHEN 'Activa' THEN 3 ELSE 4 END,
             p.fecha_inicio DESC, p.id_promocion DESC
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
