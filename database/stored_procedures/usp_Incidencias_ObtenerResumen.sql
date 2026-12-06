-- Indicadores del resumen de Servicio al Cliente:
--   casos_abiertos       Pendiente + En proceso
--   resueltos_mes        casos cerrados en el mes actual
--   horas_promedio       tiempo promedio de resolucion (registro -> cierre) de esos casos; NULL si no hay
-- Los 5 casos recientes se obtienen con usp_Incidencias_Listar (pagina 1, tamano 5).
CREATE OR ALTER PROCEDURE dbo.usp_Incidencias_ObtenerResumen
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @inicio_mes DATETIME = DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1);

    SELECT
        (SELECT COUNT(*) FROM INCIDENCIAS WHERE estado IN ('Pendiente', 'En proceso')) AS casos_abiertos,
        COUNT(*) AS resueltos_mes,
        CAST(AVG(DATEDIFF(MINUTE, fecha_registro, fecha_cierre) / 60.0) AS DECIMAL(10, 1)) AS horas_promedio
    FROM INCIDENCIAS
    WHERE estado = 'Resuelta' AND fecha_cierre >= @inicio_mes;
END
GO
