-- Actualiza los datos de contacto de un cliente (RF01). El DNI y la fecha de
-- registro no se modifican. Errores: 50104 cliente no encontrado, 50102 correo repetido.
CREATE OR ALTER PROCEDURE dbo.usp_Clientes_Actualizar
    @id_cliente INT,
    @nombres    NVARCHAR(80),
    @apellidos  NVARCHAR(100),
    @telefono   NVARCHAR(20),
    @correo     NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @correo = LOWER(LTRIM(RTRIM(@correo)));

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Clientes_Actualizar;

        DECLARE @id_usuario INT;
        SELECT @id_usuario = USUARIOS_id_usuario FROM CLIENTES WITH (UPDLOCK) WHERE id_cliente = @id_cliente;
        IF @id_usuario IS NULL
            THROW 50104, N'Cliente no encontrado', 1;

        IF EXISTS (SELECT 1 FROM USUARIOS WITH (UPDLOCK, HOLDLOCK)
                   WHERE correo = @correo AND id_usuario <> @id_usuario)
            THROW 50102, N'Ese correo ya está registrado', 1;

        UPDATE CLIENTES
        SET nombres = LTRIM(RTRIM(@nombres)), apellidos = LTRIM(RTRIM(@apellidos)), telefono = LTRIM(RTRIM(@telefono))
        WHERE id_cliente = @id_cliente;

        UPDATE USUARIOS SET correo = @correo WHERE id_usuario = @id_usuario;

        IF @tc = 0 COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Clientes_Actualizar;
        THROW;
    END CATCH
END
GO
