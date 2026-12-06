-- Crea una promocion en Borrador asignada a uno o mas segmentos (RF03, Anexo 6.3).
-- @segmentos: JSON con los id de segmento, por ejemplo [3,4].
-- @id_empleado: autor (empleado de Marketing); NULL si la crea el Administrador.
-- @aplica_a, @tope_descuento, @id_juego: consumo al que se aplica, tope en soles y juego (opcionales).
-- Errores 506xx (ver mensajes).
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_Crear
    @codigo            NVARCHAR(20),
    @nombre            NVARCHAR(100),
    @descripcion       NVARCHAR(500),
    @descuento         DECIMAL(5, 2),
    @puntos_requeridos INT,
    @cupos             INT,
    @fecha_inicio      DATE,
    @fecha_fin         DATE,
    @segmentos         NVARCHAR(MAX),
    @id_empleado       INT = NULL,
    @aplica_a          NVARCHAR(30)   = N'Todos',
    @tope_descuento    DECIMAL(12, 2) = NULL,
    @id_juego          INT            = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    SET @codigo = UPPER(LTRIM(RTRIM(@codigo)));

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Promociones_Crear;

        DECLARE @ids TABLE (id_segmento INT PRIMARY KEY);
        EXEC dbo.usp_Promociones_ValidarDatos @codigo, @nombre, @descripcion, @descuento, @puntos_requeridos, @cupos,
             @fecha_inicio, @fecha_fin, @segmentos, @aplica_a, @tope_descuento, @id_juego;
        INSERT INTO @ids SELECT DISTINCT CAST(value AS INT) FROM OPENJSON(@segmentos);

        IF EXISTS (SELECT 1 FROM PROMOCIONES WITH (UPDLOCK, HOLDLOCK) WHERE codigo = @codigo)
            THROW 50601, N'Ya existe una promoción con ese código', 1;

        INSERT INTO PROMOCIONES (codigo, nombre, descuento, descripcion, puntos_requeridos, cupos, fecha_inicio, fecha_fin,
                                 estado, EMPLEADOS_id_autor, aplica_a, tope_descuento, JUEGOS_id_juego)
        VALUES (@codigo, LTRIM(RTRIM(@nombre)), @descuento, LTRIM(RTRIM(@descripcion)), @puntos_requeridos, @cupos,
                @fecha_inicio, @fecha_fin, 'Borrador', @id_empleado, @aplica_a, @tope_descuento, @id_juego);
        DECLARE @id_promocion INT = SCOPE_IDENTITY();

        INSERT INTO PROMOCION_SEGMENTO (PROMOCIONES_id_promocion, SEGMENTOS_id_segmento)
        SELECT @id_promocion, id_segmento FROM @ids;

        IF @tc = 0 COMMIT;
        SELECT @id_promocion AS id_promocion;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Promociones_Crear;
        THROW;
    END CATCH
END
GO
