-- El Administrador devuelve a Marketing una promocion en Borrador con una observacion obligatoria.
-- La promocion sigue en Borrador y la observacion queda visible para Marketing.
-- Errores: 50609 no encontrada, 50614 no esta en Borrador, 50613 observacion vacia o muy larga.
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_Devolver
    @id_promocion INT,
    @id_usuario   INT,
    @observacion  NVARCHAR(4000)
AS
BEGIN
    SET NOCOUNT ON;
    SET @observacion = NULLIF(LTRIM(RTRIM(@observacion)), '');

    DECLARE @estado VARCHAR(20) = (SELECT estado FROM PROMOCIONES WHERE id_promocion = @id_promocion);
    IF @estado IS NULL
        THROW 50609, N'Promoción no encontrada', 1;
    IF @estado <> 'Borrador'
        THROW 50614, N'Solo se pueden devolver promociones en Borrador', 1;
    IF @observacion IS NULL
        THROW 50613, N'La observación es obligatoria para devolver la promoción', 1;
    IF LEN(@observacion) > 500
        THROW 50613, N'La observación admite como máximo 500 caracteres', 1;

    UPDATE PROMOCIONES
    SET observacion_revision = @observacion, USUARIOS_id_aprobador = NULL, fecha_aprobacion = NULL
    WHERE id_promocion = @id_promocion AND estado = 'Borrador';
END
GO
