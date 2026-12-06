-- Detalle de una promocion, con los id de sus segmentos como JSON ([3,4]) para el formulario.
-- Sin filas si no existe.
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_Obtener
    @id_promocion INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        p.id_promocion, p.codigo, p.nombre, p.descripcion, p.descuento, p.puntos_requeridos, p.cupos,
        p.cupos - ISNULL(cj.canjes, 0) AS cupos_disponibles, ISNULL(cj.canjes, 0) AS canjes,
        p.fecha_inicio, p.fecha_fin, p.estado,
        e.nombres + N' ' + e.apellidos AS autor,
        p.observacion_revision, p.fecha_aprobacion,
        N'[' + ISNULL(STUFF((SELECT N',' + CAST(ps.SEGMENTOS_id_segmento AS NVARCHAR(10)) FROM PROMOCION_SEGMENTO ps
                             WHERE ps.PROMOCIONES_id_promocion = p.id_promocion ORDER BY ps.SEGMENTOS_id_segmento
                             FOR XML PATH('')), 1, 1, N''), N'') + N']' AS segmentos_json,
        STUFF((SELECT N', ' + s.nombre FROM PROMOCION_SEGMENTO ps INNER JOIN SEGMENTOS s ON s.id_segmento = ps.SEGMENTOS_id_segmento
               WHERE ps.PROMOCIONES_id_promocion = p.id_promocion ORDER BY s.id_segmento
               FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(200)'), 1, 2, N'') AS segmentos,
        p.aplica_a, p.tope_descuento, p.JUEGOS_id_juego AS id_juego, j.nombre AS juego,
        p.motivo_suspension, p.fecha_suspension
    FROM PROMOCIONES p
    LEFT JOIN EMPLEADOS e ON e.id_empleado = p.EMPLEADOS_id_autor
    LEFT JOIN JUEGOS j ON j.id_juego = p.JUEGOS_id_juego
    OUTER APPLY (SELECT COUNT(*) AS canjes FROM CANJES_PROMOCIONES c
                 WHERE c.PROMOCIONES_id_promocion = p.id_promocion AND c.estado = 'Completado') cj
    WHERE p.id_promocion = @id_promocion;
END
GO
