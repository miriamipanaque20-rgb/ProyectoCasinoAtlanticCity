-- Datos para el ingreso por correo (Cliente y Administrador).
-- Devuelve el hash: la verificacion de la contrasena ocurre en el backend.
-- Sin filas si el correo no existe.
CREATE OR ALTER PROCEDURE dbo.usp_Auth_ObtenerUsuarioPorCorreo
    @correo NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        u.id_usuario,
        u.correo,
        u.password_hash,
        u.estado,
        u.bloqueado_hasta,
        CAST(CASE WHEN u.bloqueado_hasta > GETDATE() THEN 1 ELSE 0 END AS BIT) AS bloqueado,
        u.debe_cambiar_password,
        r.nombre        AS rol,
        c.id_cliente,
        c.nombres,
        c.apellidos,
        c.fecha_consentimiento
    FROM USUARIOS u
    INNER JOIN ROLES r ON r.id_rol = u.ROLES_id_rol
    LEFT JOIN CLIENTES c ON c.USUARIOS_id_usuario = u.id_usuario
    WHERE u.correo = LTRIM(RTRIM(@correo));   -- la intercalacion de la base no distingue mayusculas
END
GO
