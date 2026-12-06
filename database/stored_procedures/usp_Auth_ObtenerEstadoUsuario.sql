-- Estado y rol vigentes de un usuario. El backend lo consulta en cada peticion
-- para bloquear a un usuario que paso a Inactivo aunque su sesion siga vigente.
CREATE OR ALTER PROCEDURE dbo.usp_Auth_ObtenerEstadoUsuario
    @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.id_usuario, u.estado, r.nombre AS rol
    FROM USUARIOS u
    INNER JOIN ROLES r ON r.id_rol = u.ROLES_id_rol
    WHERE u.id_usuario = @id_usuario;
END
GO
