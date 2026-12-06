-- El Administrador reactiva una promocion Suspendida que no vencio (cambio `correcciones-y-promociones`, H4).
-- Queda Aprobada y se aplican las transiciones: Activa si hoy esta en sus fechas (con el aviso normal a
-- quienes nunca lo recibieron) o Agotada si no tiene cupos. Si vuelve a Activa, avisa "disponible de nuevo"
-- a quienes ya habian recibido su aviso y no la canjearon.
-- Errores: 50609 no encontrada, 50620 no esta Suspendida, 50621 ya vencio.
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_Reactivar
    @id_promocion INT,
    @id_usuario   INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Promociones_Reactivar;

        DECLARE @estado VARCHAR(20), @nombre NVARCHAR(100), @fin DATE;
        SELECT @estado = estado, @nombre = nombre, @fin = fecha_fin
        FROM PROMOCIONES WITH (UPDLOCK, HOLDLOCK) WHERE id_promocion = @id_promocion;
        IF @estado IS NULL
            THROW 50609, N'Promoción no encontrada', 1;
        IF @estado <> 'Suspendida'
            THROW 50620, N'Solo se reactivan promociones Suspendidas', 1;
        IF @fin < CAST(GETDATE() AS DATE)
            THROW 50621, N'La promoción ya venció y no se puede reactivar', 1;

        -- Clientes que ya habian recibido el aviso de activacion (antes de aplicar las transiciones)
        DECLARE @avisados TABLE (id_usuario INT PRIMARY KEY);
        INSERT INTO @avisados SELECT DISTINCT USUARIOS_id_usuario FROM NOTIFICACIONES
        WHERE PROMOCIONES_id_promocion = @id_promocion;

        UPDATE PROMOCIONES
        SET estado = 'Aprobada', motivo_suspension = NULL, fecha_suspension = NULL, USUARIOS_id_suspension = NULL
        WHERE id_promocion = @id_promocion;

        DECLARE @avisos INT = 0, @nuevos INT = 0;
        EXEC dbo.usp_Promociones_AplicarTransiciones @avisos = @nuevos OUTPUT;

        IF (SELECT estado FROM PROMOCIONES WHERE id_promocion = @id_promocion) = 'Activa'
        BEGIN
            INSERT INTO NOTIFICACIONES (mensaje, fecha, estado, USUARIOS_id_usuario, PROMOCIONES_id_promocion)
            SELECT LEFT(N'La promoción ' + @nombre + N' está disponible de nuevo', 500), GETDATE(), 'No leida', a.id_usuario, NULL
            FROM @avisados a
            WHERE NOT EXISTS (SELECT 1 FROM CANJES_PROMOCIONES cj
                              INNER JOIN CLIENTES c ON c.id_cliente = cj.CLIENTES_id_cliente
                              WHERE c.USUARIOS_id_usuario = a.id_usuario AND cj.PROMOCIONES_id_promocion = @id_promocion
                                AND cj.estado = 'Completado');
            SET @avisos = @@ROWCOUNT;
        END

        IF @tc = 0 COMMIT;
        SELECT id_promocion, estado, ISNULL(@nuevos, 0) + @avisos AS avisos FROM PROMOCIONES WHERE id_promocion = @id_promocion;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Promociones_Reactivar;
        THROW;
    END CATCH
END
GO
