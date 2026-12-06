-- Cambia el estado de un caso (RF04, Anexo 6.4).
-- Transiciones validas: Pendiente -> En proceso, Pendiente -> Resuelta, En proceso -> Resuelta.
-- Al resolver exige la solucion y guarda la fecha de cierre. Registra el cambio en el historial
-- y avisa al cliente con un vinculo a su caso (H8). La vuelta atras es usp_Incidencias_Reabrir.
-- @id_empleado queda como responsable; es NULL cuando actua el Administrador (no es empleado)
-- y en ese caso el responsable no cambia.
CREATE OR ALTER PROCEDURE dbo.usp_Incidencias_CambiarEstado
    @id_incidencia INT,
    @estado_nuevo  NVARCHAR(20),
    @id_empleado   INT = NULL,
    @respuesta     NVARCHAR(4000) = NULL,
    @comentario    NVARCHAR(4000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @respuesta = NULLIF(LTRIM(RTRIM(@respuesta)), '');
    SET @comentario = NULLIF(LTRIM(RTRIM(@comentario)), '');

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Incidencias_CambiarEstado;

        DECLARE @actual NVARCHAR(20);
        SELECT @actual = estado FROM INCIDENCIAS WITH (UPDLOCK, HOLDLOCK) WHERE id_incidencia = @id_incidencia;
        IF @actual IS NULL
            THROW 50308, N'Caso no encontrado', 1;
        IF @estado_nuevo IS NULL OR @estado_nuevo NOT IN (N'Pendiente', N'En proceso', N'Resuelta')
            THROW 50314, N'Estado no válido', 1;
        IF @actual = N'Resuelta'
            THROW 50309, N'El caso ya está resuelto y no puede cambiar de estado', 1;
        IF NOT ((@actual = N'Pendiente' AND @estado_nuevo IN (N'En proceso', N'Resuelta'))
                OR (@actual = N'En proceso' AND @estado_nuevo = N'Resuelta'))
        BEGIN
            DECLARE @msg NVARCHAR(200) = CONCAT(N'Cambio de estado no permitido: ', @actual, N' a ', @estado_nuevo);
            THROW 50310, @msg, 1;
        END
        IF @estado_nuevo = N'Resuelta' AND @respuesta IS NULL
            THROW 50311, N'La solución es obligatoria para resolver el caso', 1;
        IF LEN(@respuesta) > 500
            THROW 50312, N'La solución admite como máximo 500 caracteres', 1;
        IF LEN(@comentario) > 500
            THROW 50313, N'El comentario admite como máximo 500 caracteres', 1;
        IF @id_empleado IS NOT NULL AND NOT EXISTS (SELECT 1 FROM EMPLEADOS WHERE id_empleado = @id_empleado)
            THROW 50315, N'Empleado no encontrado', 1;

        DECLARE @ahora DATETIME = GETDATE();

        UPDATE INCIDENCIAS
        SET estado = @estado_nuevo,
            EMPLEADOS_id_empleado = ISNULL(@id_empleado, EMPLEADOS_id_empleado),
            respuesta_solucion = CASE WHEN @estado_nuevo = N'Resuelta' THEN @respuesta ELSE respuesta_solucion END,
            fecha_cierre = CASE WHEN @estado_nuevo = N'Resuelta' THEN @ahora ELSE NULL END
        WHERE id_incidencia = @id_incidencia;

        INSERT INTO HISTORIAL_INCIDENCIAS (INCIDENCIAS_id_incidencia, EMPLEADOS_id_empleado, estado_anterior, estado_nuevo, comentario, fecha_cambio)
        VALUES (@id_incidencia, @id_empleado, @actual, @estado_nuevo, @comentario, @ahora);

        -- Aviso al cliente con vinculo a su caso (H8)
        INSERT INTO NOTIFICACIONES (mensaje, fecha, estado, USUARIOS_id_usuario, INCIDENCIAS_id_incidencia)
        SELECT CASE WHEN @estado_nuevo = N'Resuelta'
                    THEN N'Tu caso ' + i.numero_caso + N' se resolvió. Revisa la respuesta'
                    ELSE N'Tu caso ' + i.numero_caso + N' está En proceso' END,
               @ahora, 'No leida', c.USUARIOS_id_usuario, i.id_incidencia
        FROM INCIDENCIAS i INNER JOIN CLIENTES c ON c.id_cliente = i.CLIENTES_id_cliente
        WHERE i.id_incidencia = @id_incidencia;

        IF @tc = 0 COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Incidencias_CambiarEstado;
        THROW;
    END CATCH
END
GO
