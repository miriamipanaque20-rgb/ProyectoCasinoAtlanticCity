-- Codigos de canje de un cliente ("Mis codigos"), del mas reciente al mas antiguo (cambio `codigo-canje`).
-- Estado calculado: Usado si tiene fecha de uso o si es un canje anterior al codigo (sin codigo);
-- Vencido si no se uso y la promocion ya termino; Disponible en otro caso.
CREATE OR ALTER PROCEDURE dbo.usp_Canjes_ListarPorCliente
    @id_cliente INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);

    SELECT c.id_canje, c.codigo, c.fecha_canje, c.fecha_uso,
           p.id_promocion, p.codigo AS codigo_promocion, p.nombre AS promocion, p.descuento, p.fecha_fin AS vence,
           CASE WHEN c.fecha_uso IS NOT NULL OR c.codigo IS NULL THEN 'Usado'
                WHEN p.fecha_fin < @hoy THEN 'Vencido'
                ELSE 'Disponible' END AS estado_codigo,
           p.aplica_a, p.tope_descuento
    FROM CANJES_PROMOCIONES c
    INNER JOIN PROMOCIONES p ON p.id_promocion = c.PROMOCIONES_id_promocion
    WHERE c.CLIENTES_id_cliente = @id_cliente AND c.estado = 'Completado'
    ORDER BY c.fecha_canje DESC, c.id_canje DESC;
END
GO
