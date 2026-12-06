-- Hash de la contrasena de un usuario, para verificar la actual antes de cambiarla.
-- Sin filas si el usuario no existe.
CREATE OR ALTER PROCEDURE dbo.usp_Usuarios_ObtenerCredencial
    @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.id_usuario, u.password_hash, u.estado, r.nombre AS rol
    FROM USUARIOS u INNER JOIN ROLES r ON r.id_rol = u.ROLES_id_rol
    WHERE u.id_usuario = @id_usuario;
END
GO
