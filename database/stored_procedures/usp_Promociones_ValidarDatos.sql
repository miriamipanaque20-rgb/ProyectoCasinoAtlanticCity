-- Validaciones comunes de los datos de una promocion (crear y editar).
-- Lanza el error 506xx correspondiente; no devuelve filas si todo es valido.
-- @aplica_a, @tope_descuento e @id_juego: alcance, tope y juego (H5 y H7), opcionales.
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_ValidarDatos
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
    IF NULLIF(LTRIM(RTRIM(@codigo)), '') IS NULL OR NULLIF(LTRIM(RTRIM(@nombre)), '') IS NULL
       OR NULLIF(LTRIM(RTRIM(@descripcion)), '') IS NULL
        THROW 50605, N'Completa el código, el nombre y la descripción de la promoción', 1;
    IF @descuento IS NULL OR @descuento NOT BETWEEN 0 AND 100
        THROW 50606, N'El descuento debe estar entre 0 y 100', 1;
    IF @puntos_requeridos IS NULL OR @puntos_requeridos < 0
        THROW 50607, N'Los puntos requeridos no pueden ser negativos', 1;
    IF @cupos IS NULL OR @cupos < 1
        THROW 50608, N'La promoción debe tener al menos 1 cupo', 1;
    IF @fecha_inicio IS NULL OR @fecha_fin IS NULL
        THROW 50605, N'Indica la fecha de inicio y la fecha de fin', 1;
    IF @fecha_fin < @fecha_inicio
        THROW 50602, N'La fecha de fin no puede ser anterior a la fecha de inicio', 1;
    IF @segmentos IS NULL OR ISJSON(@segmentos) = 0
       OR NOT EXISTS (SELECT 1 FROM OPENJSON(@segmentos))
        THROW 50603, N'Elige al menos un segmento', 1;
    IF EXISTS (SELECT 1 FROM OPENJSON(@segmentos) j
               WHERE TRY_CAST(j.value AS INT) IS NULL
                  OR NOT EXISTS (SELECT 1 FROM SEGMENTOS s WHERE s.id_segmento = TRY_CAST(j.value AS INT)))
        THROW 50604, N'Uno de los segmentos elegidos no existe', 1;
    -- Alcance, tope y juego (cambio `correcciones-y-promociones`, H5 y H7)
    IF @aplica_a IS NULL OR @aplica_a NOT IN (N'Todos', N'Bar', N'Restaurante', N'Juego', N'Entradas y eventos', N'Estacionamiento')
        THROW 50615, N'Elige a qué consumo se aplica el descuento', 1;
    IF @tope_descuento IS NOT NULL AND (@tope_descuento <= 0 OR @tope_descuento > 100000)
        THROW 50616, N'El tope de descuento debe ser mayor que cero y de hasta S/ 100,000', 1;
    IF @id_juego IS NOT NULL AND NOT EXISTS (SELECT 1 FROM JUEGOS WHERE id_juego = @id_juego)
        THROW 50617, N'El juego elegido no existe', 1;
END
GO
