-- Comprobantes de un cliente, del mas reciente al mas antiguo, con los puntos que
-- abono cada uno (0 si no abono) y su estado (Vigente o Anulado, con motivo y fecha).
-- Error 50104 si el cliente no existe.
CREATE OR ALTER PROCEDURE dbo.usp_Comprobantes_ListarPorCliente
    @id_cliente INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM CLIENTES WHERE id_cliente = @id_cliente)
        THROW 50104, N'Cliente no encontrado', 1;

    SELECT k.id_comprobante, k.tipo, k.numero, k.fecha_emision, k.total, ISNULL(m.puntos, 0) AS puntos,
           k.estado, k.motivo_anulacion, k.fecha_anulacion
    FROM COMPROBANTES k
    LEFT JOIN MOVIMIENTOS_PUNTOS m ON m.COMPROBANTES_id_comprobante = k.id_comprobante
                                  AND m.tipo_movimiento = 'Acumulacion'
    WHERE k.CLIENTES_id_cliente = @id_cliente
    ORDER BY k.fecha_emision DESC, k.id_comprobante DESC;
END
GO
