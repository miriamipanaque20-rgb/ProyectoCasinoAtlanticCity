-- Registra el resultado de un intento de ingreso (cambio `cuentas-y-seguridad`, H13).
-- Exitoso: reinicia la cuenta de intentos. Fallido: la suma y, al llegar a 5, bloquea la
-- cuenta 15 minutos y reinicia la cuenta. Devuelve si el intento provoco el bloqueo.
CREATE OR ALTER PROCEDURE dbo.usp_Auth_RegistrarIntento
    @id_usuario INT,
    @exitoso    BIT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MAX_INTENTOS INT = 5, @MINUTOS_BLOQUEO INT = 15;
    DECLARE @bloqueada BIT = 0;

    IF @exitoso = 1
        UPDATE USUARIOS SET intentos_fallidos = 0, bloqueado_hasta = NULL WHERE id_usuario = @id_usuario;
    ELSE
    BEGIN
        UPDATE USUARIOS
        SET @bloqueada = CASE WHEN intentos_fallidos + 1 >= @MAX_INTENTOS THEN 1 ELSE 0 END,
            bloqueado_hasta = CASE WHEN intentos_fallidos + 1 >= @MAX_INTENTOS
                                   THEN DATEADD(MINUTE, @MINUTOS_BLOQUEO, GETDATE()) ELSE bloqueado_hasta END,
            intentos_fallidos = CASE WHEN intentos_fallidos + 1 >= @MAX_INTENTOS THEN 0 ELSE intentos_fallidos + 1 END
        WHERE id_usuario = @id_usuario;
    END

    SELECT @bloqueada AS bloqueada,
           (SELECT bloqueado_hasta FROM USUARIOS WHERE id_usuario = @id_usuario) AS bloqueado_hasta;
END
GO
