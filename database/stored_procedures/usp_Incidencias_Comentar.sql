-- Comentario en un caso abierto (cambio `atencion-e-integracion`, H9). No cambia el estado.
-- Autor: @id_cliente (el propio cliente; un caso ajeno responde como inexistente) o, si es NULL,
-- un empleado (@id_empleado; NULL cuando comenta el Administrador). Si comenta un empleado o el
-- Administrador, se avisa al cliente con un vinculo al caso (H8).
-- Errores: 50308 caso no encontrado, 50316 comentario vacio o largo, 50317 caso resuelto.
CREATE OR ALTER PROCEDURE dbo.usp_Incidencias_Comentar
    @id_incidencia INT,
    @comentario    NVARCHAR(4000),
    @id_cliente    INT = NULL,
    @id_empleado   INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @comentario = NULLIF(LTRIM(RTRIM(@comentario)), N'');

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Incidencias_Comentar;

        DECLARE @estado VARCHAR(20), @numero VARCHAR(20), @dueno INT;
        SELECT @estado = estado, @numero = numero_caso, @dueno = CLIENTES_id_cliente
        FROM INCIDENCIAS WITH (UPDLOCK, HOLDLOCK) WHERE id_incidencia = @id_incidencia;
        IF @estado IS NULL OR (@id_cliente IS NOT NULL AND @dueno <> @id_cliente)
            THROW 50308, N'Caso no encontrado', 1;
        IF @comentario IS NULL
            THROW 50316, N'Escribe el comentario', 1;
        IF LEN(@comentario) > 500
            THROW 50316, N'El comentario admite como máximo 500 caracteres', 1;
        IF @estado = 'Resuelta'
            THROW 50317, N'El caso está resuelto y no admite comentarios', 1;

        DECLARE @ahora DATETIME = GETDATE();
        INSERT INTO HISTORIAL_INCIDENCIAS (INCIDENCIAS_id_incidencia, EMPLEADOS_id_empleado, CLIENTES_id_cliente,
                                           estado_anterior, estado_nuevo, comentario, fecha_cambio, tipo)
        VALUES (@id_incidencia, CASE WHEN @id_cliente IS NULL THEN @id_empleado END, @id_cliente,
                @estado, @estado, @comentario, @ahora, 'Comentario');

        IF @id_cliente IS NULL
            INSERT INTO NOTIFICACIONES (mensaje, fecha, estado, USUARIOS_id_usuario, INCIDENCIAS_id_incidencia)
            SELECT N'Servicio al Cliente comentó tu caso ' + @numero, @ahora, 'No leida', c.USUARIOS_id_usuario, @id_incidencia
            FROM CLIENTES c WHERE c.id_cliente = @dueno;

        IF @tc = 0 COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Incidencias_Comentar;
        THROW;
    END CATCH
END
GO
