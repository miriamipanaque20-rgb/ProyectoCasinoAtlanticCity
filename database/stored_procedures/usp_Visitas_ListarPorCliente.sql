-- Historial de visitas de un cliente, de la mas reciente a la mas antigua, paginado.
CREATE OR ALTER PROCEDURE dbo.usp_Visitas_ListarPorCliente
    @id_cliente INT,
    @pagina     INT = 1,
    @tamano     INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    IF @pagina IS NULL OR @pagina < 1 SET @pagina = 1;
    IF @tamano IS NULL OR @tamano NOT BETWEEN 1 AND 100 SET @tamano = 20;

    SELECT
        v.id_visita, v.fecha_visita, v.estado,
        j.nombre AS juego,
        e.nombres + N' ' + e.apellidos AS empleado,
        COUNT(*) OVER () AS total
    FROM VISITAS v
    LEFT JOIN JUEGOS j    ON j.id_juego = v.JUEGOS_id_juego
    LEFT JOIN EMPLEADOS e ON e.id_empleado = v.EMPLEADOS_id_empleado
    WHERE v.CLIENTES_id_cliente = @id_cliente
    ORDER BY v.fecha_visita DESC, v.id_visita DESC
    OFFSET (@pagina - 1) * @tamano ROWS FETCH NEXT @tamano ROWS ONLY;
END
GO
