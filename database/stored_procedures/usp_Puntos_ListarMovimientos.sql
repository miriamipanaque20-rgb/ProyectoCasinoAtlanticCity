-- Historial de movimientos de puntos de un cliente, del mas reciente al mas antiguo.
-- Filtros opcionales: rango de fechas (inclusivo), tipo y texto del concepto.
-- saldo = saldo acumulado despues de cada movimiento, calculado sobre TODOS los
-- movimientos del cliente (incluidos los que el filtro deja fuera).
CREATE OR ALTER PROCEDURE dbo.usp_Puntos_ListarMovimientos
    @id_cliente INT,
    @desde      DATE = NULL,
    @hasta      DATE = NULL,
    @tipo       NVARCHAR(30) = NULL,
    @concepto   NVARCHAR(150) = NULL,
    @pagina     INT = 1,
    @tamano     INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;
    SET @tipo = NULLIF(LTRIM(RTRIM(@tipo)), '');
    SET @concepto = NULLIF(LTRIM(RTRIM(@concepto)), '');
    DECLARE @patron NVARCHAR(160) =
        N'%' + REPLACE(REPLACE(REPLACE(@concepto, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    WITH movimientos AS (
        SELECT
            id_movimiento, fecha, concepto, tipo_movimiento, puntos,
            SUM(puntos) OVER (ORDER BY fecha, id_movimiento ROWS UNBOUNDED PRECEDING) AS saldo
        FROM MOVIMIENTOS_PUNTOS
        WHERE CLIENTES_id_cliente = @id_cliente
    )
    SELECT id_movimiento, fecha, concepto, tipo_movimiento, puntos, saldo, COUNT(*) OVER () AS total
    FROM movimientos
    WHERE (@desde IS NULL OR fecha >= @desde)
      AND (@hasta IS NULL OR fecha < DATEADD(DAY, 1, @hasta))
      AND (@tipo IS NULL OR tipo_movimiento = @tipo)
      AND (@concepto IS NULL OR concepto LIKE @patron)
    ORDER BY fecha DESC, id_movimiento DESC
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
