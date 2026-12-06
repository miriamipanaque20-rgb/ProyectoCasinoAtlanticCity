-- Saldo de puntos de un cliente: suma de todos sus movimientos (Anexo 6.2).
CREATE OR ALTER PROCEDURE dbo.usp_Puntos_ObtenerSaldo
    @id_cliente INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT ISNULL(SUM(puntos), 0) AS saldo
    FROM MOVIMIENTOS_PUNTOS
    WHERE CLIENTES_id_cliente = @id_cliente;
END
GO
