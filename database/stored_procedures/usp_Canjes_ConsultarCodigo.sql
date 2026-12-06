-- Consulta de un codigo de canje por un sistema externo (la caja), cambio `codigo-canje`.
-- Devuelve el DNI completo: el backend lo enmascara antes de responder.
-- Incluye el consumo al que se aplica el descuento y el tope en soles (H5). Una promocion
-- suspendida no invalida sus codigos: solo cuenta la fecha de fin.
-- Error 50708 si el codigo no existe.
CREATE OR ALTER PROCEDURE dbo.usp_Canjes_ConsultarCodigo
    @codigo VARCHAR(12)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);

    IF NOT EXISTS (SELECT 1 FROM CANJES_PROMOCIONES WHERE codigo = @codigo AND estado = 'Completado')
        THROW 50708, N'El código de canje no existe', 1;

    SELECT c.codigo, c.fecha_canje, c.fecha_uso, c.referencia_uso,
           p.codigo AS codigo_promocion, p.nombre AS promocion, p.descuento, p.fecha_fin AS vence,
           cl.nombres + N' ' + cl.apellidos AS cliente, cl.dni,
           CASE WHEN c.fecha_uso IS NOT NULL THEN 'Usado'
                WHEN p.fecha_fin < @hoy THEN 'Vencido'
                ELSE 'Disponible' END AS estado_codigo,
           p.aplica_a, p.tope_descuento
    FROM CANJES_PROMOCIONES c
    INNER JOIN PROMOCIONES p ON p.id_promocion = c.PROMOCIONES_id_promocion
    INNER JOIN CLIENTES cl ON cl.id_cliente = c.CLIENTES_id_cliente
    WHERE c.codigo = @codigo;
END
GO
