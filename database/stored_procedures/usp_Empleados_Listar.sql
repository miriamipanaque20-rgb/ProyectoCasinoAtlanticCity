-- Empleados para el Administrador, cambio `cuentas-y-seguridad` (H2). Filtros por gerencia y
-- texto (codigo, nombre o correo). Paginado.
CREATE OR ALTER PROCEDURE dbo.usp_Empleados_Listar
    @id_gerencia INT = NULL,
    @texto       NVARCHAR(100) = NULL,
    @pagina      INT = 1,
    @tamano      INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;
    SET @texto = NULLIF(LTRIM(RTRIM(@texto)), N'');

    SELECT e.id_empleado, e.codigo_empleado, e.nombres, e.apellidos, e.cargo,
           g.id_gerencia, g.nombre AS gerencia, u.id_usuario, u.correo, u.estado,
           CAST(CASE WHEN u.bloqueado_hasta > GETDATE() THEN 1 ELSE 0 END AS BIT) AS bloqueado_por_intentos,
           u.debe_cambiar_password,
           COUNT(*) OVER () AS total
    FROM EMPLEADOS e
    INNER JOIN USUARIOS u ON u.id_usuario = e.USUARIOS_id_usuario
    INNER JOIN GERENCIAS g ON g.id_gerencia = e.GERENCIAS_id_gerencia
    WHERE (@id_gerencia IS NULL OR e.GERENCIAS_id_gerencia = @id_gerencia)
      AND (@texto IS NULL OR e.codigo_empleado LIKE N'%' + @texto + N'%'
           OR e.nombres + N' ' + e.apellidos LIKE N'%' + @texto + N'%' OR u.correo LIKE N'%' + @texto + N'%')
    ORDER BY e.codigo_empleado
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
