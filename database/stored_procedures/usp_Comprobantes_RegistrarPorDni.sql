-- Registra un comprobante para el cliente con ese DNI (cambio `atencion-e-integracion`, H11).
-- Lo usan la importacion por CSV y la API de la caja; delega en usp_Comprobantes_Registrar para que
-- las reglas y los puntos sean exactamente los mismos que en el registro manual.
-- Errores: 50106 no hay un cliente con ese DNI, y los de usp_Comprobantes_Registrar.
CREATE OR ALTER PROCEDURE dbo.usp_Comprobantes_RegistrarPorDni
    @dni           VARCHAR(15),
    @tipo          NVARCHAR(20),
    @numero        NVARCHAR(30),
    @fecha_emision DATE,
    @total         DECIMAL(12, 2)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id_cliente INT = (SELECT id_cliente FROM CLIENTES WHERE dni = LTRIM(RTRIM(@dni)));
    IF @id_cliente IS NULL
        THROW 50106, N'No hay un cliente con ese DNI', 1;
    EXEC dbo.usp_Comprobantes_Registrar @id_cliente, @tipo, @numero, @fecha_emision, @total;
END
GO
