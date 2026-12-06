-- Registra un comprobante de consumo de un cliente y abona sus puntos (Anexo 6.2:
-- +1 punto por cada S/ 10 completos del total), todo en una transaccion.
-- Errores: 50104 cliente no encontrado, 50901 comprobante repetido, 50902 fecha futura,
-- 50903 total no mayor que cero, 50904 numero con formato invalido, 50905 tipo invalido.
CREATE OR ALTER PROCEDURE dbo.usp_Comprobantes_Registrar
    @id_cliente    INT,
    @tipo          NVARCHAR(20),
    @numero        NVARCHAR(30),
    @fecha_emision DATE,
    @total         DECIMAL(12, 2)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @SOLES_POR_PUNTO INT = 10;   -- Anexo 6.2
    DECLARE @tc INT = @@TRANCOUNT;
    SET @tipo = LTRIM(RTRIM(@tipo));
    SET @numero = UPPER(LTRIM(RTRIM(@numero)));

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Comprobantes_Registrar;

        IF NOT EXISTS (SELECT 1 FROM CLIENTES WHERE id_cliente = @id_cliente)
            THROW 50104, N'Cliente no encontrado', 1;
        IF @tipo IS NULL OR @tipo NOT IN (N'Boleta', N'Factura')
            THROW 50905, N'El tipo de comprobante debe ser Boleta o Factura', 1;
        IF @numero IS NULL OR @numero NOT LIKE N'[A-Z][0-9][0-9][0-9]-[0-9]%'
           OR SUBSTRING(@numero, 6, 30) LIKE N'%[^0-9]%' OR LEN(@numero) > 13
            THROW 50904, N'El número debe tener el formato serie-correlativo, por ejemplo B001-000123', 1;
        IF @fecha_emision IS NULL OR @fecha_emision > CAST(GETDATE() AS DATE)
            THROW 50902, N'La fecha de emisión no puede ser posterior a hoy', 1;
        IF @total IS NULL OR @total <= 0
            THROW 50903, N'El total debe ser mayor que cero', 1;
        IF EXISTS (SELECT 1 FROM COMPROBANTES WITH (UPDLOCK, HOLDLOCK) WHERE tipo = @tipo AND numero = @numero)
            THROW 50901, N'Ese comprobante ya está registrado', 1;

        INSERT INTO COMPROBANTES (tipo, numero, fecha_emision, total, CLIENTES_id_cliente)
        VALUES (@tipo, @numero, @fecha_emision, @total, @id_cliente);
        DECLARE @id_comprobante INT = SCOPE_IDENTITY();

        DECLARE @puntos INT = CAST(FLOOR(@total / @SOLES_POR_PUNTO) AS INT);
        IF @puntos > 0
            INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente,
                                            VISITAS_id_visita, COMPROBANTES_id_comprobante)
            VALUES ('Acumulacion', N'Consumo ' + @numero, @puntos, GETDATE(), @id_cliente, NULL, @id_comprobante);

        IF @tc = 0 COMMIT;
        SELECT @id_comprobante AS id_comprobante, @puntos AS puntos,
               (SELECT ISNULL(SUM(puntos), 0) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @id_cliente) AS saldo;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Comprobantes_Registrar;
        THROW;
    END CATCH
END
GO
