-- Historial de un caso en orden cronologico: cambios de estado y comentarios (tipo), con su autor
-- (empleado o cliente; sin ninguno, el Administrador).
CREATE OR ALTER PROCEDURE dbo.usp_Incidencias_ObtenerHistorial
    @id_incidencia INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        h.id_historial, h.estado_anterior, h.estado_nuevo, h.comentario, h.fecha_cambio,
        e.nombres + N' ' + e.apellidos AS empleado,
        h.tipo, CAST(CASE WHEN h.CLIENTES_id_cliente IS NOT NULL THEN 1 ELSE 0 END AS BIT) AS es_cliente,
        cl.nombres + N' ' + cl.apellidos AS cliente
    FROM HISTORIAL_INCIDENCIAS h
    LEFT JOIN EMPLEADOS e ON e.id_empleado = h.EMPLEADOS_id_empleado
    LEFT JOIN CLIENTES cl ON cl.id_cliente = h.CLIENTES_id_cliente
    WHERE h.INCIDENCIAS_id_incidencia = @id_incidencia
    ORDER BY h.fecha_cambio, h.id_historial;
END
GO
