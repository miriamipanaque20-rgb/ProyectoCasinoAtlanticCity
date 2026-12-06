-- Perfil completo de un cliente: contacto, segmento vigente, saldo y referente.
-- Sin filas si el cliente no existe. El enmascaramiento por rol lo hace el backend.
CREATE OR ALTER PROCEDURE dbo.usp_Clientes_ObtenerPerfil
    @id_cliente INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);

    SELECT
        c.id_cliente, c.dni, c.nombres, c.apellidos, c.telefono, u.correo,
        c.fecha_registro, u.id_usuario, u.estado,
        seg.segmento, ISNULL(pt.saldo, 0) AS saldo,
        ref.id_cliente AS id_referente,
        ref.dni AS dni_referente,
        ref.nombres + N' ' + ref.apellidos AS nombre_referente
    FROM CLIENTES c
    INNER JOIN USUARIOS u ON u.id_usuario = c.USUARIOS_id_usuario
    LEFT JOIN CLIENTES ref ON ref.id_cliente = c.CLIENTES_id_referente
    OUTER APPLY (
        SELECT TOP 1 s.nombre AS segmento
        FROM CLIENTE_SEGMENTO cs
        INNER JOIN SEGMENTOS s ON s.id_segmento = cs.SEGMENTOS_id_segmento
        WHERE cs.CLIENTES_id_cliente = c.id_cliente
          AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
        ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC
    ) seg
    OUTER APPLY (SELECT SUM(m.puntos) AS saldo FROM MOVIMIENTOS_PUNTOS m WHERE m.CLIENTES_id_cliente = c.id_cliente) pt
    WHERE c.id_cliente = @id_cliente;
END
GO
