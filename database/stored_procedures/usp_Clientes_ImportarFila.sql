-- Importa una fila del CSV de inscripciones y membresias (RF06, Anexo 6.5).
-- Si el DNI existe, actualiza los datos de contacto (no toca puntos, segmento ni acceso).
-- Si no existe, crea el cliente con usuario Inactivo, segmento Bronce y bono de bienvenida.
-- La contrasena guardada no es un hash valido: nadie puede ingresar hasta la activacion.
-- Cada llamada es una transaccion: una fila con error no afecta a las demas.
-- Errores: los de usp_Clientes_Registrar y usp_Clientes_Actualizar (50102 correo repetido).
CREATE OR ALTER PROCEDURE dbo.usp_Clientes_ImportarFila
    @dni       NVARCHAR(15),
    @nombres   NVARCHAR(80),
    @apellidos NVARCHAR(100),
    @telefono  NVARCHAR(20),
    @correo    NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @SIN_ACCESO NVARCHAR(255) = N'!sin-acceso';
    DECLARE @tc INT = @@TRANCOUNT;
    SET @dni = LTRIM(RTRIM(@dni));

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Clientes_ImportarFila;

        DECLARE @id_cliente INT, @resultado VARCHAR(20);
        SELECT @id_cliente = id_cliente FROM CLIENTES WITH (UPDLOCK, HOLDLOCK) WHERE dni = @dni;

        IF @id_cliente IS NOT NULL
        BEGIN
            EXEC dbo.usp_Clientes_Actualizar @id_cliente, @nombres, @apellidos, @telefono, @correo;
            SET @resultado = 'Actualizado';
        END
        ELSE
        BEGIN
            EXEC dbo.usp_Clientes_Registrar @dni, @nombres, @apellidos, @telefono, @correo, @SIN_ACCESO, NULL,
                 @estado_usuario = 'Inactivo', @devolver = 0, @id_cliente_out = @id_cliente OUTPUT;
            SET @resultado = 'Creado';
        END

        IF @tc = 0 COMMIT;
        SELECT @resultado AS resultado, @id_cliente AS id_cliente;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Clientes_ImportarFila;
        THROW;
    END CATCH
END
GO
