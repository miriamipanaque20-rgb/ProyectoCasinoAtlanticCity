-- Registra un empleado con el siguiente codigo EMP### libre, cambio `cuentas-y-seguridad` (H2).
-- Crea el usuario (rol Empleado, Activo, debe cambiar la contrasena temporal) en una transaccion.
-- Errores: 50102 correo repetido, 50124 gerencia inexistente.
CREATE OR ALTER PROCEDURE dbo.usp_Empleados_Registrar
    @nombres       NVARCHAR(80),
    @apellidos     NVARCHAR(100),
    @cargo         NVARCHAR(50),
    @id_gerencia   INT,
    @correo        NVARCHAR(100),
    @password_hash NVARCHAR(255)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @correo = LOWER(LTRIM(RTRIM(@correo)));

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Empleados_Registrar;

        IF NOT EXISTS (SELECT 1 FROM GERENCIAS WHERE id_gerencia = @id_gerencia)
            THROW 50124, N'La gerencia no existe', 1;
        IF EXISTS (SELECT 1 FROM USUARIOS WITH (UPDLOCK, HOLDLOCK) WHERE correo = @correo)
            THROW 50102, N'Ese correo ya está registrado', 1;

        -- Siguiente numero libre de los codigos EMP###
        DECLARE @numero INT = 1 + ISNULL((
            SELECT MAX(TRY_CAST(SUBSTRING(codigo_empleado, 4, 10) AS INT))
            FROM EMPLEADOS WITH (UPDLOCK, HOLDLOCK) WHERE codigo_empleado LIKE 'EMP%'), 0);
        DECLARE @codigo VARCHAR(20) = 'EMP' + RIGHT('000' + CAST(@numero AS VARCHAR(10)), CASE WHEN @numero > 999 THEN 4 ELSE 3 END);

        INSERT INTO USUARIOS (correo, password_hash, estado, ROLES_id_rol, debe_cambiar_password)
        SELECT @correo, @password_hash, 'Activo', id_rol, 1 FROM ROLES WHERE nombre = 'Empleado';
        DECLARE @id_usuario INT = SCOPE_IDENTITY();

        INSERT INTO EMPLEADOS (codigo_empleado, nombres, apellidos, cargo, USUARIOS_id_usuario, GERENCIAS_id_gerencia)
        VALUES (@codigo, LTRIM(RTRIM(@nombres)), LTRIM(RTRIM(@apellidos)), LTRIM(RTRIM(@cargo)), @id_usuario, @id_gerencia);
        DECLARE @id_empleado INT = SCOPE_IDENTITY();

        IF @tc = 0 COMMIT;
        SELECT @id_empleado AS id_empleado, @codigo AS codigo_empleado, @id_usuario AS id_usuario;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Empleados_Registrar;
        THROW;
    END CATCH
END
GO
