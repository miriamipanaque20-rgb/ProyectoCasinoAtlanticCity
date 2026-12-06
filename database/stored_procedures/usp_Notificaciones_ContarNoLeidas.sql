-- Cantidad de avisos no leidos de un usuario (campana de la cabecera del portal).
CREATE OR ALTER PROCEDURE dbo.usp_Notificaciones_ContarNoLeidas
    @id_usuario INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT COUNT(*) AS no_leidas
    FROM NOTIFICACIONES
    WHERE USUARIOS_id_usuario = @id_usuario AND estado = 'No leida';
END
GO
