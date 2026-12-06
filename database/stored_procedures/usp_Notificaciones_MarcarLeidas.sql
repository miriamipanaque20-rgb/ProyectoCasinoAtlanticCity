-- Marca como leidos los avisos del usuario. @ids: JSON con id de avisos ([12,15]); NULL = todos.
-- Solo afecta avisos del propio usuario: los id ajenos se ignoran.
CREATE OR ALTER PROCEDURE dbo.usp_Notificaciones_MarcarLeidas
    @id_usuario INT,
    @ids        NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @ids = NULLIF(LTRIM(RTRIM(@ids)), '');
    IF @ids IS NOT NULL AND ISJSON(@ids) = 0
        THROW 50811, N'Lista de avisos no válida', 1;

    UPDATE NOTIFICACIONES
    SET estado = 'Leida'
    WHERE USUARIOS_id_usuario = @id_usuario
      AND estado = 'No leida'
      AND (@ids IS NULL OR id_notificacion IN (SELECT TRY_CAST(value AS INT) FROM OPENJSON(@ids)));

    SELECT @@ROWCOUNT AS marcadas;
END
GO
