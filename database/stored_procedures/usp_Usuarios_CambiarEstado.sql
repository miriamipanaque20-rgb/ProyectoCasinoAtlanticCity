-- Bloquea (Inactivo) o desbloquea (Activo) el acceso de un usuario, cambio `cuentas-y-seguridad` (H2).
-- Errores: 50121 usuario no encontrado, 50122 estado invalido, 50123 el Administrador no puede bloquearse.
CREATE OR ALTER PROCEDURE dbo.usp_Usuarios_CambiarEstado
    @id_usuario INT,
    @estado     VARCHAR(20),
    @id_admin   INT
AS
BEGIN
    SET NOCOUNT ON;
    IF @estado NOT IN ('Activo', 'Inactivo')
        THROW 50122, N'El estado debe ser Activo o Inactivo', 1;
    IF NOT EXISTS (SELECT 1 FROM USUARIOS WHERE id_usuario = @id_usuario)
        THROW 50121, N'Usuario no encontrado', 1;
    IF @estado = 'Inactivo' AND @id_usuario = @id_admin
        THROW 50123, N'No puedes bloquear tu propia cuenta', 1;

    UPDATE USUARIOS
    SET estado = @estado,
        intentos_fallidos = CASE WHEN @estado = 'Activo' THEN 0 ELSE intentos_fallidos END,
        bloqueado_hasta = CASE WHEN @estado = 'Activo' THEN NULL ELSE bloqueado_hasta END
    WHERE id_usuario = @id_usuario;

    SELECT u.id_usuario, u.estado, r.nombre AS rol
    FROM USUARIOS u INNER JOIN ROLES r ON r.id_rol = u.ROLES_id_rol WHERE u.id_usuario = @id_usuario;
END
GO
