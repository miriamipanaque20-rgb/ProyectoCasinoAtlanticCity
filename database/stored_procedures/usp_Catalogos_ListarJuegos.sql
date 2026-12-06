-- Lista los juegos (registro de visitas).
CREATE OR ALTER PROCEDURE dbo.usp_Catalogos_ListarJuegos
AS
BEGIN
    SET NOCOUNT ON;
    SELECT id_juego, nombre, descripcion
    FROM JUEGOS
    ORDER BY nombre;
END
GO
