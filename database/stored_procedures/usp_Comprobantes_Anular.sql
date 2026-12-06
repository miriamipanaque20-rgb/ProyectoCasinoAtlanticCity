-- Anula un comprobante Vigente de un cliente (cambio `correcciones-y-promociones`, H3).
-- En una transaccion: el comprobante queda Anulado con motivo, fecha y usuario, y los puntos
-- que abono se descuentan con un movimiento de tipo Ajuste vinculado al comprobante.
-- El saldo nunca queda negativo: si el cliente ya uso esos puntos, se rechaza.
-- Errores: 50906 no encontrado (o de otro cliente), 50907 ya anulado, 50908 motivo vacio o largo,
--          50909 saldo insuficiente.
CREATE OR ALTER PROCEDURE dbo.usp_Comprobantes_Anular
    @id_cliente     INT,
    @id_comprobante INT,
    @motivo         NVARCHAR(400),
    @id_usuario     INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @motivo = NULLIF(LTRIM(RTRIM(@motivo)), N'');

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Comprobantes_Anular;

        IF @motivo IS NULL
            THROW 50908, N'El motivo es obligatorio', 1;
        IF LEN(@motivo) > 300
            THROW 50908, N'El motivo admite como máximo 300 caracteres', 1;

        DECLARE @estado VARCHAR(20), @numero VARCHAR(30);
        SELECT @estado = estado, @numero = numero
        FROM COMPROBANTES WITH (UPDLOCK, HOLDLOCK)
        WHERE id_comprobante = @id_comprobante AND CLIENTES_id_cliente = @id_cliente;
        IF @estado IS NULL
            THROW 50906, N'Comprobante no encontrado', 1;
        IF @estado = 'Anulado'
            THROW 50907, N'El comprobante ya está anulado', 1;

        -- El bloqueo del cliente serializa los cambios de su saldo (igual que el canje)
        DECLARE @x INT;
        SELECT @x = id_cliente FROM CLIENTES WITH (UPDLOCK, HOLDLOCK) WHERE id_cliente = @id_cliente;

        DECLARE @puntos INT = ISNULL((SELECT puntos FROM MOVIMIENTOS_PUNTOS
                                      WHERE COMPROBANTES_id_comprobante = @id_comprobante
                                        AND tipo_movimiento = 'Acumulacion'), 0);
        DECLARE @saldo INT = (SELECT ISNULL(SUM(puntos), 0) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @id_cliente);
        IF @saldo < @puntos
        BEGIN
            DECLARE @msg NVARCHAR(300) = CONCAT(N'El saldo del cliente (', @saldo, N' puntos) no alcanza para descontar los ',
                                                @puntos, N' puntos de este comprobante');
            THROW 50909, @msg, 1;
        END

        UPDATE COMPROBANTES
        SET estado = 'Anulado', motivo_anulacion = @motivo, fecha_anulacion = GETDATE(), USUARIOS_id_anulador = @id_usuario
        WHERE id_comprobante = @id_comprobante;

        IF @puntos > 0
            INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente,
                                            VISITAS_id_visita, COMPROBANTES_id_comprobante)
            VALUES ('Ajuste', N'Anulación ' + @numero, -@puntos, GETDATE(), @id_cliente, NULL, @id_comprobante);

        IF @tc = 0 COMMIT;
        SELECT @id_comprobante AS id_comprobante, @numero AS numero, @puntos AS puntos_descontados,
               @saldo - @puntos AS saldo;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Comprobantes_Anular;
        THROW;
    END CATCH
END
GO
