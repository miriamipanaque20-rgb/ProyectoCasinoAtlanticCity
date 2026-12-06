-- =====================================================================
-- 900_sincronizar_secuencias.sql
-- Ajusta la secuencia del numero de caso para que continue despues del
-- numero AC-#### mas alto existente. Ejecutar despues de cargar datos.
-- =====================================================================
SET NOCOUNT ON;
GO

DECLARE @siguiente BIGINT = 1 + ISNULL(
    (SELECT MAX(TRY_CAST(SUBSTRING(numero_caso, 4, 20) AS BIGINT))
     FROM INCIDENCIAS WHERE numero_caso LIKE 'AC-%'), 0);
DECLARE @sql NVARCHAR(300) =
    N'ALTER SEQUENCE dbo.SEQ_NUMERO_CASO RESTART WITH ' + CAST(@siguiente AS NVARCHAR(20)) + N';';
EXEC sp_executesql @sql;
GO
