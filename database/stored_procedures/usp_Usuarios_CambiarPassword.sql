-- Guarda una nueva contrasena (hash generado por el backend), cambio `cuentas-y-seguridad` (H1).
-- @debe_cambiar = 0: el usuario cambio su propia contrasena.
-- @debe_cambiar = 1: restablecimiento por otra persona; ademas limpia intentos y bloqueo temporal.
-- Error 50121 si el usuario no existe.
CREATE OR ALTER PROCEDURE dbo.usp_Usuarios_CambiarPassword
    @id_usuario    INT,
    @password_hash NVARCHAR(255),
    @debe_cambiar  BIT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM USUARIOS WHERE id_usuario = @id_usuario)
        THROW 50121, N'Usuario no encontrado', 1;

    UPDATE USUARIOS
    SET password_hash = @password_hash,
        debe_cambiar_password = @debe_cambiar,
        intentos_fallidos = CASE WHEN @debe_cambiar = 1 THEN 0 ELSE intentos_fallidos END,
        bloqueado_hasta = CASE WHEN @debe_cambiar = 1 THEN NULL ELSE bloqueado_hasta END
    WHERE id_usuario = @id_usuario;

    SELECT id_usuario, debe_cambiar_password FROM USUARIOS WHERE id_usuario = @id_usuario;
END
GO
