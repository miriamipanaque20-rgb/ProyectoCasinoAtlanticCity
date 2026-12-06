-- Asigna una contrasena a un cliente sin acceso (por ejemplo, importado por CSV) y
-- deja su usuario Activo. El hash lo genera el backend.
-- Errores: 50104 cliente no encontrado, 50105 el cliente ya tiene acceso.
CREATE OR ALTER PROCEDURE dbo.usp_Clientes_Activar
    @id_cliente    INT,
    @password_hash NVARCHAR(255)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Clientes_Activar;

        DECLARE @id_usuario INT, @estado VARCHAR(20);
        SELECT @id_usuario = u.id_usuario, @estado = u.estado
        FROM CLIENTES c INNER JOIN USUARIOS u WITH (UPDLOCK) ON u.id_usuario = c.USUARIOS_id_usuario
        WHERE c.id_cliente = @id_cliente;

        IF @id_usuario IS NULL
            THROW 50104, N'Cliente no encontrado', 1;
        IF @estado = 'Activo'
            THROW 50105, N'El cliente ya tiene acceso al portal', 1;

        UPDATE USUARIOS SET password_hash = @password_hash, estado = 'Activo' WHERE id_usuario = @id_usuario;

        IF @tc = 0 COMMIT;
        SELECT @id_cliente AS id_cliente, 'Activo' AS estado;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Clientes_Activar;
        THROW;
    END CATCH
END
GO
