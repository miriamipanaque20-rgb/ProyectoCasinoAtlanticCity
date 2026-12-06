-- Indicadores del resumen de Marketing: promociones por aprobar (Borrador) y activas,
-- canjes del mes actual y clientes con segmento vigente. La distribucion por segmento
-- se obtiene con usp_Segmentacion_Resumen.
CREATE OR ALTER PROCEDURE dbo.usp_Marketing_Resumen
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @inicio_mes DATETIME = DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1);
    SELECT
        (SELECT COUNT(*) FROM PROMOCIONES WHERE estado = 'Borrador') AS por_aprobar,
        (SELECT COUNT(*) FROM PROMOCIONES WHERE estado = 'Activa') AS activas,
        (SELECT COUNT(*) FROM CANJES_PROMOCIONES WHERE estado = 'Completado' AND fecha_canje >= @inicio_mes) AS canjes_mes,
        (SELECT COUNT(*) FROM CLIENTES) AS clientes;
END
GO
