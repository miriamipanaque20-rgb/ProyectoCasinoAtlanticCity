-- Datos de un adjunto para su descarga, incluido el cliente dueno del caso,
-- para que el backend valide el permiso antes de entregar el archivo.
CREATE OR ALTER PROCEDURE dbo.usp_Adjuntos_Obtener
    @id_adjunto INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        a.id_adjunto, a.INCIDENCIAS_id_incidencia AS id_incidencia, i.CLIENTES_id_cliente AS id_cliente,
        a.nombre_archivo, a.tipo_archivo, a.ruta_url
    FROM ADJUNTOS_INCIDENCIA a
    INNER JOIN INCIDENCIAS i ON i.id_incidencia = a.INCIDENCIAS_id_incidencia
    WHERE a.id_adjunto = @id_adjunto;
END
GO
