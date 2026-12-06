-- Registra una visita finalizada y otorga los puntos del Anexo 6.2:
--   +50 al cliente, solo en su primera visita del dia.
--   +200 al cliente referente, cuando el cliente referido hace su primera visita.
-- @id_empleado es NULL cuando registra el Administrador (no es empleado).
-- Errores: 50201 cliente no encontrado, 50202 juego no encontrado, 50203 empleado no encontrado.
CREATE OR ALTER PROCEDURE dbo.usp_Visitas_Registrar
    @id_cliente  INT,
    @id_empleado INT = NULL,
    @id_juego    INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @PUNTOS_VISITA INT = 50;      -- Anexo 6.2
    DECLARE @PUNTOS_REFERIDO INT = 200;   -- Anexo 6.2
    DECLARE @tc INT = @@TRANCOUNT;

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Visitas_Registrar;

        -- El bloqueo de la fila del cliente serializa las visitas simultaneas del mismo cliente
        DECLARE @existe BIT = 0, @id_referente INT = NULL;
        SELECT @existe = 1, @id_referente = CLIENTES_id_referente
        FROM CLIENTES WITH (UPDLOCK, HOLDLOCK) WHERE id_cliente = @id_cliente;
        IF @existe = 0
            THROW 50201, N'Cliente no encontrado', 1;
        IF @id_juego IS NOT NULL AND NOT EXISTS (SELECT 1 FROM JUEGOS WHERE id_juego = @id_juego)
            THROW 50202, N'Juego no encontrado', 1;
        IF @id_empleado IS NOT NULL AND NOT EXISTS (SELECT 1 FROM EMPLEADOS WHERE id_empleado = @id_empleado)
            THROW 50203, N'Empleado no encontrado', 1;

        DECLARE @primera_visita BIT =
            CASE WHEN EXISTS (SELECT 1 FROM VISITAS WHERE CLIENTES_id_cliente = @id_cliente) THEN 0 ELSE 1 END;
        DECLARE @ahora DATETIME = GETDATE();
        DECLARE @hoy DATE = CAST(@ahora AS DATE);

        INSERT INTO VISITAS (fecha_visita, estado, CLIENTES_id_cliente, EMPLEADOS_id_empleado, JUEGOS_id_juego)
        VALUES (@ahora, 'Finalizada', @id_cliente, @id_empleado, @id_juego);
        DECLARE @id_visita INT = SCOPE_IDENTITY();

        DECLARE @puntos INT = 0, @puntos_referente INT = 0;

        IF NOT EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS
                       WHERE CLIENTES_id_cliente = @id_cliente AND concepto = 'Visita a sala'
                         AND fecha >= @hoy AND fecha < DATEADD(DAY, 1, @hoy))
        BEGIN
            INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
            VALUES ('Acumulacion', 'Visita a sala', @PUNTOS_VISITA, @ahora, @id_cliente, @id_visita);
            SET @puntos = @PUNTOS_VISITA;
        END

        -- El movimiento del referente se vincula a la visita del referido que lo origino
        IF @primera_visita = 1 AND @id_referente IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS m
                           INNER JOIN VISITAS v ON v.id_visita = m.VISITAS_id_visita
                           WHERE m.CLIENTES_id_cliente = @id_referente AND m.concepto = 'Cliente referido'
                             AND v.CLIENTES_id_cliente = @id_cliente)
        BEGIN
            INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
            VALUES ('Acumulacion', 'Cliente referido', @PUNTOS_REFERIDO, @ahora, @id_referente, @id_visita);
            SET @puntos_referente = @PUNTOS_REFERIDO;
        END

        IF @tc = 0 COMMIT;
        SELECT @id_visita AS id_visita, @puntos AS puntos_otorgados,
               @id_referente AS id_referente, @puntos_referente AS puntos_referente;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Visitas_Registrar;
        THROW;
    END CATCH
END
GO
