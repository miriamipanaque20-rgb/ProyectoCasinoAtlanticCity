-- Marca un codigo de canje como usado desde un sistema externo (la caja), cambio `codigo-canje`.
-- Un codigo se usa una sola vez: el bloqueo de la fila serializa usos simultaneos.
-- Errores: 50708 no existe, 50709 ya usado, 50710 vencido, 50712 referencia vacia.
CREATE OR ALTER PROCEDURE dbo.usp_Canjes_UsarCodigo
    @codigo     VARCHAR(12),
    @referencia NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
    SET @referencia = NULLIF(LTRIM(RTRIM(@referencia)), N'');

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Canjes_UsarCodigo;

        IF @referencia IS NULL
            THROW 50712, N'Indica la referencia del pago', 1;

        DECLARE @id_canje INT, @fecha_uso DATETIME, @vence DATE;
        SELECT @id_canje = c.id_canje, @fecha_uso = c.fecha_uso, @vence = p.fecha_fin
        FROM CANJES_PROMOCIONES c WITH (UPDLOCK, HOLDLOCK)
        INNER JOIN PROMOCIONES p ON p.id_promocion = c.PROMOCIONES_id_promocion
        WHERE c.codigo = @codigo AND c.estado = 'Completado';

        IF @id_canje IS NULL
            THROW 50708, N'El código de canje no existe', 1;
        IF @fecha_uso IS NOT NULL
            THROW 50709, N'Este código ya fue usado', 1;
        IF @vence < @hoy
            THROW 50710, N'Este código venció', 1;

        UPDATE CANJES_PROMOCIONES SET fecha_uso = GETDATE(), referencia_uso = @referencia
        WHERE id_canje = @id_canje AND fecha_uso IS NULL;

        IF @tc = 0 COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Canjes_UsarCodigo;
        THROW;
    END CATCH

    EXEC dbo.usp_Canjes_ConsultarCodigo @codigo;
END
GO
