-- Edita los datos y segmentos de una promocion. Solo en Borrador (Anexo 6.3).
-- Errores: 50609 no encontrada, 50610 no esta en Borrador, 50601 codigo repetido y los de validacion.
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_Actualizar
    @id_promocion      INT,
    @codigo            NVARCHAR(20),
    @nombre            NVARCHAR(100),
    @descripcion       NVARCHAR(500),
    @descuento         DECIMAL(5, 2),
    @puntos_requeridos INT,
    @cupos             INT,
    @fecha_inicio      DATE,
    @fecha_fin         DATE,
    @segmentos         NVARCHAR(MAX),
    @aplica_a          NVARCHAR(30)   = N'Todos',
    @tope_descuento    DECIMAL(12, 2) = NULL,
    @id_juego          INT            = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @codigo = UPPER(LTRIM(RTRIM(@codigo)));

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Promociones_Actualizar;

        DECLARE @estado VARCHAR(20);
        SELECT @estado = estado FROM PROMOCIONES WITH (UPDLOCK, HOLDLOCK) WHERE id_promocion = @id_promocion;
        IF @estado IS NULL
            THROW 50609, N'Promoción no encontrada', 1;
        IF @estado <> 'Borrador'
            THROW 50610, N'Solo se pueden editar promociones en Borrador', 1;

        EXEC dbo.usp_Promociones_ValidarDatos @codigo, @nombre, @descripcion, @descuento, @puntos_requeridos, @cupos,
             @fecha_inicio, @fecha_fin, @segmentos, @aplica_a, @tope_descuento, @id_juego;

        IF EXISTS (SELECT 1 FROM PROMOCIONES WITH (UPDLOCK, HOLDLOCK) WHERE codigo = @codigo AND id_promocion <> @id_promocion)
            THROW 50601, N'Ya existe una promoción con ese código', 1;

        UPDATE PROMOCIONES
        SET codigo = @codigo, nombre = LTRIM(RTRIM(@nombre)), descripcion = LTRIM(RTRIM(@descripcion)),
            descuento = @descuento, puntos_requeridos = @puntos_requeridos, cupos = @cupos,
            fecha_inicio = @fecha_inicio, fecha_fin = @fecha_fin,
            aplica_a = @aplica_a, tope_descuento = @tope_descuento, JUEGOS_id_juego = @id_juego
        WHERE id_promocion = @id_promocion;

        DELETE FROM PROMOCION_SEGMENTO WHERE PROMOCIONES_id_promocion = @id_promocion;
        INSERT INTO PROMOCION_SEGMENTO (PROMOCIONES_id_promocion, SEGMENTOS_id_segmento)
        SELECT DISTINCT @id_promocion, CAST(value AS INT) FROM OPENJSON(@segmentos);

        IF @tc = 0 COMMIT;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Promociones_Actualizar;
        THROW;
    END CATCH
END
GO
