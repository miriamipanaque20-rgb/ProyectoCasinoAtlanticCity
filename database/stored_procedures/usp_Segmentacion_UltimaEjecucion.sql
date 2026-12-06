-- Ultima ejecucion de la segmentacion y si ya hubo un recalculo automatico hoy
-- (la tarea diaria del backend lo consulta antes de ejecutar).
CREATE OR ALTER PROCEDURE dbo.usp_Segmentacion_UltimaEjecucion
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
    SELECT
        CAST(CASE WHEN EXISTS (SELECT 1 FROM SEGMENTACION_EJECUCIONES
                               WHERE origen = 'Automatico' AND CAST(fecha AS DATE) = @hoy)
                  THEN 1 ELSE 0 END AS BIT) AS automatica_hoy,
        u.id_ejecucion, u.fecha, u.origen, u.clientes_evaluados, u.cambios
    FROM (SELECT 1 AS uno) x
    OUTER APPLY (SELECT TOP 1 id_ejecucion, fecha, origen, clientes_evaluados, cambios
                 FROM SEGMENTACION_EJECUCIONES ORDER BY fecha DESC, id_ejecucion DESC) u;
END
GO
