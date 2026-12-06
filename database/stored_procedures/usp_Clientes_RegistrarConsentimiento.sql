-- Guarda la aceptacion del tratamiento de datos personales por el cliente (Ley 29733),
-- cambio `cuentas-y-seguridad` (H19). Si ya tenia consentimiento, conserva la primera fecha.
-- Error 50104 si el cliente no existe.
CREATE OR ALTER PROCEDURE dbo.usp_Clientes_RegistrarConsentimiento
    @id_cliente INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM CLIENTES WHERE id_cliente = @id_cliente)
        THROW 50104, N'Cliente no encontrado', 1;
    UPDATE CLIENTES SET fecha_consentimiento = ISNULL(fecha_consentimiento, GETDATE()) WHERE id_cliente = @id_cliente;
    SELECT id_cliente, fecha_consentimiento FROM CLIENTES WHERE id_cliente = @id_cliente;
END
GO
