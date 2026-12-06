-- Bitacora para el Administrador, de la mas reciente a la mas antigua, cambio `cuentas-y-seguridad` (H14).
-- Filtros: rango de fechas, accion exacta y texto (actor o detalle). Paginado.
CREATE OR ALTER PROCEDURE dbo.usp_Auditoria_Listar
    @desde  DATE = NULL,
    @hasta  DATE = NULL,
    @accion NVARCHAR(60) = NULL,
    @texto  NVARCHAR(100) = NULL,
    @pagina INT = 1,
    @tamano INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;
    SET @accion = NULLIF(LTRIM(RTRIM(@accion)), N'');
    SET @texto = NULLIF(LTRIM(RTRIM(@texto)), N'');

    SELECT a.id_auditoria, a.fecha, a.USUARIOS_id_usuario AS id_usuario, a.actor, a.accion, a.entidad,
           a.id_entidad, a.detalle, COUNT(*) OVER () AS total
    FROM AUDITORIA a
    WHERE (@desde IS NULL OR a.fecha >= @desde)
      AND (@hasta IS NULL OR a.fecha < DATEADD(DAY, 1, CAST(@hasta AS DATETIME)))
      AND (@accion IS NULL OR a.accion = @accion)
      AND (@texto IS NULL OR a.actor LIKE N'%' + @texto + N'%' OR a.detalle LIKE N'%' + @texto + N'%'
           OR a.id_entidad = @texto)
    ORDER BY a.fecha DESC, a.id_auditoria DESC
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
