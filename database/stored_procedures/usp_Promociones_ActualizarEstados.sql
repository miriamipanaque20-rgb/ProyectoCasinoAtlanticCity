-- Transiciones automaticas de las promociones (lo ejecuta la tarea diaria del backend).
-- Idempotente. Devuelve cuantas se activaron, finalizaron y agotaron, y cuantos avisos se crearon.
CREATE OR ALTER PROCEDURE dbo.usp_Promociones_ActualizarEstados
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @activadas INT, @finalizadas INT, @agotadas INT, @avisos INT;
    EXEC dbo.usp_Promociones_AplicarTransiciones @activadas OUTPUT, @finalizadas OUTPUT, @agotadas OUTPUT, @avisos OUTPUT;
    SELECT @activadas AS activadas, @finalizadas AS finalizadas, @agotadas AS agotadas, @avisos AS avisos;
END
GO
