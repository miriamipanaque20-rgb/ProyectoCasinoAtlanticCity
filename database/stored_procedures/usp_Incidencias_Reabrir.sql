-- El cliente reabre su caso Resuelta hasta 15 dias despues del cierre (cambio `atencion-e-integracion`, H9).
-- El caso vuelve a Pendiente (reaparece en la bandeja), conserva su responsable y su solucion anterior
-- y pierde la fecha de cierre. La reapertura queda en el historial con el motivo y el cliente como autor.
-- Errores: 50308 caso no encontrado (o de otro cliente), 50319 no esta Resuelta, 50318 plazo vencido,
--          50320 motivo vacio o largo.
CREATE OR ALTER PROCEDURE dbo.usp_Incidencias_Reabrir
    @id_incidencia INT,
    @id_cliente    INT,
    @motivo        NVARCHAR(4000)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @DIAS_PARA_REABRIR INT = 15;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @motivo = NULLIF(LTRIM(RTRIM(@motivo)), N'');

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Incidencias_Reabrir;

        DECLARE @estado VARCHAR(20), @cierre DATETIME, @dueno INT;
        SELECT @estado = estado, @cierre = fecha_cierre, @dueno = CLIENTES_id_cliente
        FROM INCIDENCIAS WITH (UPDLOCK, HOLDLOCK) WHERE id_incidencia = @id_incidencia;
        IF @estado IS NULL OR @dueno <> @id_cliente
            THROW 50308, N'Caso no encontrado', 1;
        IF @estado <> 'Resuelta'
            THROW 50319, N'Solo se reabren casos resueltos', 1;
        IF @motivo IS NULL
            THROW 50320, N'Cuéntanos por qué reabres el caso', 1;
        IF LEN(@motivo) > 500
            THROW 50320, N'El motivo admite como máximo 500 caracteres', 1;
        IF DATEDIFF(DAY, @cierre, GETDATE()) > @DIAS_PARA_REABRIR
            THROW 50318, N'El plazo de 15 días para reabrir este caso ya venció. Registra un caso nuevo', 1;

        DECLARE @ahora DATETIME = GETDATE();
        UPDATE INCIDENCIAS SET estado = 'Pendiente', fecha_cierre = NULL WHERE id_incidencia = @id_incidencia;

        INSERT INTO HISTORIAL_INCIDENCIAS (INCIDENCIAS_id_incidencia, EMPLEADOS_id_empleado, CLIENTES_id_cliente,
                                           estado_anterior, estado_nuevo, comentario, fecha_cambio, tipo)
        VALUES (@id_incidencia, NULL, @id_cliente, 'Resuelta', 'Pendiente', @motivo, @ahora, 'Estado');

        IF @tc = 0 COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Incidencias_Reabrir;
        THROW;
    END CATCH
END
GO
