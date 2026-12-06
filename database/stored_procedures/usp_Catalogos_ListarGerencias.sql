-- Lista las gerencias (selector del ingreso de empleados).
CREATE OR ALTER PROCEDURE dbo.usp_Catalogos_ListarGerencias
AS
BEGIN
    SET NOCOUNT ON;
    SELECT id_gerencia, nombre
    FROM GERENCIAS
    ORDER BY nombre;
END
GO
