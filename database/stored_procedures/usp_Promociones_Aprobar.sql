-- El Administrador aprueba una promocion en Borrador (decision del usuario, Anexo 6.3 actualizado).
-- Registra quien y cuando aprobo; si hoy esta dentro de sus fechas pasa a Activa y se avisa a los clientes.
-- Errores: 50609 no encontrada, 50611 no esta en Borrador, 50612 ya vencio.
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_Aprobar
    @id_promocion INT,
    @id_usuario   INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Promociones_Aprobar;

        DECLARE @estado VARCHAR(20), @fecha_fin DATE;
        SELECT @estado = estado, @fecha_fin = fecha_fin
        FROM PROMOCIONES WITH (UPDLOCK, HOLDLOCK) WHERE id_promocion = @id_promocion;
        IF @estado IS NULL
            THROW 50609, N'Promoción no encontrada', 1;
        IF @estado <> 'Borrador'
            THROW 50611, N'Solo se pueden aprobar promociones en Borrador', 1;
        IF @fecha_fin < CAST(GETDATE() AS DATE)
            THROW 50612, N'La promoción ya venció. Corrige sus fechas antes de aprobarla', 1;

        UPDATE PROMOCIONES
        SET estado = 'Aprobada', USUARIOS_id_aprobador = @id_usuario, fecha_aprobacion = GETDATE(),
            observacion_revision = NULL
        WHERE id_promocion = @id_promocion;

        DECLARE @avisos INT;
        EXEC dbo.usp_Promociones_AplicarTransiciones @avisos = @avisos OUTPUT;

        IF @tc = 0 COMMIT;
        SELECT id_promocion, estado, @avisos AS avisos FROM PROMOCIONES WHERE id_promocion = @id_promocion;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Promociones_Aprobar;
        THROW;
    END CATCH
END
GO
