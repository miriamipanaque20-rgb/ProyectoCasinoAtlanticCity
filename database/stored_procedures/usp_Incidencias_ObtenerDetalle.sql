-- Detalle de un caso. Si se indica @id_cliente, solo lo devuelve cuando el caso
-- pertenece a ese cliente (un caso ajeno se comporta como inexistente).
CREATE OR ALTER PROCEDURE dbo.usp_Incidencias_ObtenerDetalle
    @id_incidencia INT,
    @id_cliente    INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        i.id_incidencia, i.numero_caso, i.tipo,
        cat.id_categoria, cat.nombre AS categoria,
        i.asunto, i.descripcion, i.estado, i.respuesta_solucion,
        i.fecha_registro, i.fecha_cierre,
        c.id_cliente, c.nombres + N' ' + c.apellidos AS cliente, c.dni AS dni_cliente,
        e.id_empleado AS id_responsable, e.nombres + N' ' + e.apellidos AS responsable
    FROM INCIDENCIAS i
    INNER JOIN CLIENTES c ON c.id_cliente = i.CLIENTES_id_cliente
    INNER JOIN CATEGORIAS_INCIDENCIAS cat ON cat.id_categoria = i.CATEGORIAS_INCIDENCIAS_id_categoria
    LEFT JOIN EMPLEADOS e ON e.id_empleado = i.EMPLEADOS_id_empleado
    WHERE i.id_incidencia = @id_incidencia
      AND (@id_cliente IS NULL OR i.CLIENTES_id_cliente = @id_cliente);
END
GO
