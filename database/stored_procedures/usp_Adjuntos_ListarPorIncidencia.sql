-- Adjuntos de un caso (sin la ruta interna del archivo).
CREATE OR ALTER PROCEDURE dbo.usp_Adjuntos_ListarPorIncidencia
    @id_incidencia INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT id_adjunto, nombre_archivo, tipo_archivo, fecha_carga
    FROM ADJUNTOS_INCIDENCIA
    WHERE INCIDENCIAS_id_incidencia = @id_incidencia
    ORDER BY fecha_carga, id_adjunto;
END
GO
