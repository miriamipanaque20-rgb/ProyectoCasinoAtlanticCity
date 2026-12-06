-- Avisos de un usuario, del mas reciente al mas antiguo, paginados.
CREATE OR ALTER PROCEDURE dbo.usp_Notificaciones_ListarPorUsuario
    @id_usuario INT,
    @pagina     INT = 1,
    @tamano     INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;

    SELECT id_notificacion, mensaje, fecha, estado, PROMOCIONES_id_promocion AS id_promocion,
           COUNT(*) OVER () AS total, INCIDENCIAS_id_incidencia AS id_incidencia
    FROM NOTIFICACIONES
    WHERE USUARIOS_id_usuario = @id_usuario
    ORDER BY fecha DESC, id_notificacion DESC
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
