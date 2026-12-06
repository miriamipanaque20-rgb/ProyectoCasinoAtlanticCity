-- Busca clientes por DNI completo, nombre, apellido o correo (RF01).
-- Paginado; la columna total trae la cantidad de resultados sin paginar.
-- Devuelve datos completos: el enmascaramiento por rol lo hace el backend.
CREATE OR ALTER PROCEDURE dbo.usp_Clientes_Buscar
    @texto  NVARCHAR(100) = NULL,
    @pagina INT = 1,
    @tamano INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
    SET @texto = NULLIF(LTRIM(RTRIM(@texto)), '');
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;

    -- Los comodines escritos por el usuario se buscan como texto literal
    DECLARE @patron NVARCHAR(110) =
        N'%' + REPLACE(REPLACE(REPLACE(@texto, N'[', N'[[]'), N'%', N'[%]'), N'_', N'[_]') + N'%';

    SELECT
        c.id_cliente, c.dni, c.nombres, c.apellidos, c.telefono, u.correo,
        c.fecha_registro, u.estado, seg.segmento, ISNULL(pt.saldo, 0) AS saldo,
        COUNT(*) OVER () AS total
    FROM CLIENTES c
    INNER JOIN USUARIOS u ON u.id_usuario = c.USUARIOS_id_usuario
    OUTER APPLY (
        SELECT TOP 1 s.nombre AS segmento
        FROM CLIENTE_SEGMENTO cs
        INNER JOIN SEGMENTOS s ON s.id_segmento = cs.SEGMENTOS_id_segmento
        WHERE cs.CLIENTES_id_cliente = c.id_cliente
          AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
        ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC
    ) seg
    OUTER APPLY (SELECT SUM(m.puntos) AS saldo FROM MOVIMIENTOS_PUNTOS m WHERE m.CLIENTES_id_cliente = c.id_cliente) pt
    WHERE @texto IS NULL
       OR c.dni = @texto
       OR (c.nombres + N' ' + c.apellidos) LIKE @patron
       OR u.correo LIKE @patron
    ORDER BY c.apellidos, c.nombres, c.id_cliente
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
