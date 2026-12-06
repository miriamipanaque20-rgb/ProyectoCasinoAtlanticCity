-- Bandeja de casos de Servicio al Cliente: del mas reciente al mas antiguo, paginada.
-- Filtros opcionales: estado, tipo, categoria y texto (numero de caso o nombre del cliente).
-- Los 5 casos recientes del resumen son la pagina 1 con @tamano = 5.
CREATE OR ALTER PROCEDURE dbo.usp_Incidencias_Listar
    @estado       NVARCHAR(20) = NULL,
    @tipo         NVARCHAR(20) = NULL,
    @id_categoria INT = NULL,
    @texto        NVARCHAR(100) = NULL,
    @pagina       INT = 1,
    @tamano       INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;
    SET @estado = NULLIF(LTRIM(RTRIM(@estado)), '');
    SET @tipo = NULLIF(LTRIM(RTRIM(@tipo)), '');
    SET @texto = NULLIF(LTRIM(RTRIM(@texto)), '');
    DECLARE @patron NVARCHAR(110) =
        N'%' + REPLACE(REPLACE(REPLACE(@texto, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SELECT
        i.id_incidencia, i.numero_caso, i.tipo, cat.nombre AS categoria, i.asunto, i.estado,
        i.fecha_registro, i.fecha_cierre,
        c.id_cliente, c.nombres + N' ' + c.apellidos AS cliente,
        e.nombres + N' ' + e.apellidos AS responsable,
        COUNT(*) OVER () AS total
    FROM INCIDENCIAS i
    INNER JOIN CLIENTES c ON c.id_cliente = i.CLIENTES_id_cliente
    INNER JOIN CATEGORIAS_INCIDENCIAS cat ON cat.id_categoria = i.CATEGORIAS_INCIDENCIAS_id_categoria
    LEFT JOIN EMPLEADOS e ON e.id_empleado = i.EMPLEADOS_id_empleado
    WHERE (@estado IS NULL OR i.estado = @estado)
      AND (@tipo IS NULL OR i.tipo = @tipo)
      AND (@id_categoria IS NULL OR i.CATEGORIAS_INCIDENCIAS_id_categoria = @id_categoria)
      AND (@texto IS NULL OR i.numero_caso LIKE @patron OR (c.nombres + N' ' + c.apellidos) LIKE @patron)
    ORDER BY i.fecha_registro DESC, i.id_incidencia DESC
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
