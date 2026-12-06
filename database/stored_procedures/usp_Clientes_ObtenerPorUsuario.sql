-- Perfil del cliente asociado a un usuario (portal del cliente).
-- Mismas columnas que usp_Clientes_ObtenerPerfil; sin filas si el usuario no es cliente.
CREATE OR ALTER PROCEDURE dbo.usp_Clientes_ObtenerPorUsuario
    @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id_cliente INT = (SELECT id_cliente FROM CLIENTES WHERE USUARIOS_id_usuario = @id_usuario);
    EXEC dbo.usp_Clientes_ObtenerPerfil @id_cliente = @id_cliente;
END
GO
