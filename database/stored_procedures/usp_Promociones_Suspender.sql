-- Suspende una promocion Aprobada o Activa (cambio `correcciones-y-promociones`, H4).
-- Deja de mostrarse y de canjearse; los codigos ya emitidos siguen sirviendo hasta la fecha de fin.
-- Si estaba Activa, avisa a los clientes que recibieron su aviso de activacion. El aviso no se
-- vincula a la promocion porque el indice unico admite un solo aviso vinculado (el de activacion).
-- Lo hacen Marketing o el Administrador (el backend controla el permiso).
-- Errores: 50609 no encontrada, 50618 estado no suspendible, 50619 motivo vacio o largo.
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_Suspender
    @id_promocion INT,
    @motivo       NVARCHAR(400),
    @id_usuario   INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @motivo = NULLIF(LTRIM(RTRIM(@motivo)), N'');

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Promociones_Suspender;

        DECLARE @estado VARCHAR(20), @nombre NVARCHAR(100);
        SELECT @estado = estado, @nombre = nombre
        FROM PROMOCIONES WITH (UPDLOCK, HOLDLOCK) WHERE id_promocion = @id_promocion;
        IF @estado IS NULL
            THROW 50609, N'Promoción no encontrada', 1;
        IF @estado NOT IN ('Aprobada', 'Activa')
            THROW 50618, N'Solo se suspenden promociones Aprobadas o Activas', 1;
        IF @motivo IS NULL
            THROW 50619, N'El motivo es obligatorio para suspender la promoción', 1;
        IF LEN(@motivo) > 300
            THROW 50619, N'El motivo admite como máximo 300 caracteres', 1;

        UPDATE PROMOCIONES
        SET estado = 'Suspendida', motivo_suspension = @motivo, fecha_suspension = GETDATE(),
            USUARIOS_id_suspension = @id_usuario
        WHERE id_promocion = @id_promocion;

        DECLARE @avisos INT = 0;
        IF @estado = 'Activa'
        BEGIN
            INSERT INTO NOTIFICACIONES (mensaje, fecha, estado, USUARIOS_id_usuario, PROMOCIONES_id_promocion)
            SELECT LEFT(N'La promoción ' + @nombre + N' se suspendió. Si ya tienes su código, puedes usarlo hasta su vencimiento.', 500),
                   GETDATE(), 'No leida', n.USUARIOS_id_usuario, NULL
            FROM NOTIFICACIONES n
            WHERE n.PROMOCIONES_id_promocion = @id_promocion;
            SET @avisos = @@ROWCOUNT;
        END

        IF @tc = 0 COMMIT;
        SELECT @id_promocion AS id_promocion, 'Suspendida' AS estado, @avisos AS avisos;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Promociones_Suspender;
        THROW;
    END CATCH
END
GO
