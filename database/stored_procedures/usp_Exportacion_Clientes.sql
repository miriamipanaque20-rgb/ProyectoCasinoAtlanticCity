-- Clientes para el CSV de exportacion (Anexo 6.5): contacto, segmento vigente,
-- fecha de registro y saldo. Devuelve el DNI y el telefono completos: el backend
-- los enmascara si quien exporta no es Administrador (Anexo 6.6).
CREATE OR ALTER PROCEDURE dbo.usp_Exportacion_Clientes
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);

    SELECT c.dni, c.nombres, c.apellidos, c.telefono, u.correo,
           seg.segmento, c.fecha_registro, ISNULL(pt.saldo, 0) AS saldo_puntos
    FROM CLIENTES c
    INNER JOIN USUARIOS u ON u.id_usuario = c.USUARIOS_id_usuario
    OUTER APPLY (SELECT TOP 1 s.nombre AS segmento
                 FROM CLIENTE_SEGMENTO cs INNER JOIN SEGMENTOS s ON s.id_segmento = cs.SEGMENTOS_id_segmento
                 WHERE cs.CLIENTES_id_cliente = c.id_cliente
                   AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
                 ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC) seg
    OUTER APPLY (SELECT SUM(m.puntos) AS saldo FROM MOVIMIENTOS_PUNTOS m WHERE m.CLIENTES_id_cliente = c.id_cliente) pt
    ORDER BY c.apellidos, c.nombres, c.id_cliente;
END
GO
