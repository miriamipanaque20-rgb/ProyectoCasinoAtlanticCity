-- Lista las categorias de casos (formulario de soporte y filtros).
CREATE OR ALTER PROCEDURE dbo.usp_Catalogos_ListarCategoriasIncidencia
AS
BEGIN
    SET NOCOUNT ON;
    SELECT id_categoria, nombre
    FROM CATEGORIAS_INCIDENCIAS
    ORDER BY nombre;
END
GO
