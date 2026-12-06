-- Casos de un cliente ("Mis casos"), del mas reciente al mas antiguo, paginado.
CREATE OR ALTER PROCEDURE dbo.usp_Incidencias_ListarPorCliente
    @id_cliente INT,
    @pagina     INT = 1,
    @tamano     INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;

    SELECT
        i.id_incidencia, i.numero_caso, i.tipo, cat.nombre AS categoria, i.asunto, i.estado,
        i.fecha_registro, i.fecha_cierre,
        COUNT(*) OVER () AS total
    FROM INCIDENCIAS i
    INNER JOIN CATEGORIAS_INCIDENCIAS cat ON cat.id_categoria = i.CATEGORIAS_INCIDENCIAS_id_categoria
    WHERE i.CLIENTES_id_cliente = @id_cliente
    ORDER BY i.fecha_registro DESC, i.id_incidencia DESC
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
