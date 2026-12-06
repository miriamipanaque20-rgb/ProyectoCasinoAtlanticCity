-- Ajuste manual de puntos de un cliente por el Administrador (cambio `correcciones-y-promociones`, H3).
-- Movimiento de tipo Ajuste con el concepto "Ajuste: <motivo>". El saldo no puede quedar negativo.
-- Errores: 50104 cliente no encontrado, 50910 cantidad cero o fuera de -10000..10000,
--          50908 motivo vacio o largo, 50909 saldo insuficiente.
CREATE OR ALTER PROCEDURE dbo.usp_Puntos_Ajustar
    @id_cliente INT,
    @puntos     INT,
    @motivo     NVARCHAR(400)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @motivo = NULLIF(LTRIM(RTRIM(@motivo)), N'');

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Puntos_Ajustar;

        DECLARE @existe BIT = 0;
        SELECT @existe = 1 FROM CLIENTES WITH (UPDLOCK, HOLDLOCK) WHERE id_cliente = @id_cliente;
        IF @existe = 0
            THROW 50104, N'Cliente no encontrado', 1;
        IF @puntos IS NULL OR @puntos = 0 OR @puntos NOT BETWEEN -10000 AND 10000
            THROW 50910, N'Indica una cantidad de puntos distinta de cero, entre -10,000 y 10,000', 1;
        IF @motivo IS NULL
            THROW 50908, N'El motivo es obligatorio', 1;
        IF LEN(@motivo) > 300
            THROW 50908, N'El motivo admite como máximo 300 caracteres', 1;

        DECLARE @saldo INT = (SELECT ISNULL(SUM(puntos), 0) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @id_cliente);
        IF @saldo + @puntos < 0
        BEGIN
            DECLARE @msg NVARCHAR(300) = CONCAT(N'El saldo del cliente (', @saldo, N' puntos) no alcanza para restar ',
                                                -@puntos, N' puntos');
            THROW 50909, @msg, 1;
        END

        INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
        VALUES ('Ajuste', LEFT(N'Ajuste: ' + @motivo, 150), @puntos, GETDATE(), @id_cliente, NULL);

        IF @tc = 0 COMMIT;
        SELECT @saldo + @puntos AS saldo;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Puntos_Ajustar;
        THROW;
    END CATCH
END
GO
