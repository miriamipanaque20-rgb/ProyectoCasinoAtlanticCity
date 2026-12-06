-- Canje de una promocion por el cliente desde su portal (RF03, Anexo 6.3).
-- En una sola transaccion: registra el canje Completado, descuenta los puntos (si requiere mas
-- de 0) y ocupa un cupo; si era el ultimo, la promocion pasa a Agotada.
-- El bloqueo de la fila de la promocion serializa los canjes simultaneos de la misma promocion.
-- Genera el codigo unico de canje AC-XXXX-XXXX (CRYPT_GEN_RANDOM, alfabeto sin 0/O/1/I/L) que el
-- cliente presenta en la caja; vence con la fecha de fin de la promocion (cambio `codigo-canje`).
-- Errores: 50701 promocion no encontrada, 50702 no disponible, 50703 otro nivel, 50704 sin cupos,
--          50705 ya usada, 50706 cliente no encontrado, 50707 saldo insuficiente,
--          50713 promocion dirigida a otro juego (H7).
CREATE OR ALTER PROCEDURE dbo.usp_Canjes_Registrar
    @id_cliente   INT,
    @id_promocion INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @tc INT = @@TRANCOUNT;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE);

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Canjes_Registrar;

        DECLARE @estado VARCHAR(20), @nombre NVARCHAR(100), @puntos INT, @cupos INT, @inicio DATE, @fin DATE;
        SELECT @estado = estado, @nombre = nombre, @puntos = puntos_requeridos, @cupos = cupos,
               @inicio = fecha_inicio, @fin = fecha_fin
        FROM PROMOCIONES WITH (UPDLOCK, HOLDLOCK) WHERE id_promocion = @id_promocion;
        IF @estado IS NULL
            THROW 50701, N'Promoción no encontrada', 1;

        -- El bloqueo del cliente serializa sus canjes (saldo consistente)
        DECLARE @existe BIT = 0;
        SELECT @existe = 1 FROM CLIENTES WITH (UPDLOCK, HOLDLOCK) WHERE id_cliente = @id_cliente;
        IF @existe = 0
            THROW 50706, N'Cliente no encontrado', 1;

        IF @estado = 'Agotada'
            THROW 50704, N'Esta promoción ya no tiene cupos', 1;
        IF @estado <> 'Activa' OR @hoy NOT BETWEEN @inicio AND @fin
            THROW 50702, N'Esta promoción no está disponible', 1;

        DECLARE @id_segmento INT = (
            SELECT TOP 1 cs.SEGMENTOS_id_segmento FROM CLIENTE_SEGMENTO cs
            WHERE cs.CLIENTES_id_cliente = @id_cliente
              AND cs.fecha_inicio <= @hoy AND (cs.fecha_fin IS NULL OR cs.fecha_fin >= @hoy)
            ORDER BY cs.fecha_inicio DESC, cs.id_cliente_segmento DESC);
        IF NOT EXISTS (SELECT 1 FROM PROMOCION_SEGMENTO
                       WHERE PROMOCIONES_id_promocion = @id_promocion AND SEGMENTOS_id_segmento = @id_segmento)
            THROW 50703, N'Esta promoción no está disponible para tu nivel', 1;

        -- Promocion dirigida a un juego: solo para clientes con esa afinidad (H7)
        DECLARE @id_juego INT = (SELECT JUEGOS_id_juego FROM PROMOCIONES WHERE id_promocion = @id_promocion);
        IF @id_juego IS NOT NULL
        BEGIN
            -- Afinidad de juego (spec `segmentacion-clientes`): juego con mas visitas finalizadas en 90 dias;
            -- en empate, el de la visita mas reciente.
            DECLARE @id_juego_afinidad INT = (
                SELECT TOP 1 v.JUEGOS_id_juego FROM VISITAS v
                WHERE v.CLIENTES_id_cliente = @id_cliente AND v.estado = 'Finalizada' AND v.JUEGOS_id_juego IS NOT NULL
                  AND v.fecha_visita >= DATEADD(DAY, -90, @hoy)
                GROUP BY v.JUEGOS_id_juego
                ORDER BY COUNT(*) DESC, MAX(v.fecha_visita) DESC, v.JUEGOS_id_juego);
            IF @id_juego_afinidad IS NULL OR @id_juego_afinidad <> @id_juego
            BEGIN
                DECLARE @msg_juego NVARCHAR(200) = N'Esta promoción es para clientes que juegan '
                    + (SELECT nombre FROM JUEGOS WHERE id_juego = @id_juego);
                THROW 50713, @msg_juego, 1;
            END
        END

        DECLARE @canjes INT = (SELECT COUNT(*) FROM CANJES_PROMOCIONES
                               WHERE PROMOCIONES_id_promocion = @id_promocion AND estado = 'Completado');
        IF @canjes >= @cupos
            THROW 50704, N'Esta promoción ya no tiene cupos', 1;

        IF EXISTS (SELECT 1 FROM CANJES_PROMOCIONES
                   WHERE CLIENTES_id_cliente = @id_cliente AND PROMOCIONES_id_promocion = @id_promocion
                     AND estado = 'Completado')
            THROW 50705, N'Ya usaste esta promoción', 1;

        DECLARE @saldo INT = (SELECT ISNULL(SUM(puntos), 0) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @id_cliente);
        IF @saldo < @puntos
        BEGIN
            DECLARE @msg NVARCHAR(200) = CONCAT(N'Te faltan ', @puntos - @saldo, N' puntos para esta promoción');
            THROW 50707, @msg, 1;
        END

        -- Codigo unico: 8 caracteres de un alfabeto de 31 (31^8 combinaciones); reintenta si ya existe
        DECLARE @ALFABETO CHAR(31) = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
        DECLARE @codigo VARCHAR(12) = NULL, @intento INT = 0, @bytes VARBINARY(8), @i INT, @c VARCHAR(8);
        WHILE @codigo IS NULL AND @intento < 5
        BEGIN
            SET @intento += 1;
            SELECT @bytes = CRYPT_GEN_RANDOM(8), @i = 1, @c = '';
            WHILE @i <= 8
            BEGIN
                SET @c += SUBSTRING(@ALFABETO, CAST(SUBSTRING(@bytes, @i, 1) AS INT) % 31 + 1, 1);
                SET @i += 1;
            END
            SET @codigo = 'AC-' + LEFT(@c, 4) + '-' + RIGHT(@c, 4);
            IF EXISTS (SELECT 1 FROM CANJES_PROMOCIONES WITH (UPDLOCK, HOLDLOCK) WHERE codigo = @codigo)
                SET @codigo = NULL;
        END
        IF @codigo IS NULL
            THROW 50711, N'No se pudo generar el código de canje. Intenta de nuevo.', 1;

        DECLARE @ahora DATETIME = GETDATE();
        INSERT INTO CANJES_PROMOCIONES (fecha_canje, estado, CLIENTES_id_cliente, PROMOCIONES_id_promocion, codigo)
        VALUES (@ahora, 'Completado', @id_cliente, @id_promocion, @codigo);
        DECLARE @id_canje INT = SCOPE_IDENTITY();

        IF @puntos > 0
            INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
            VALUES ('Canje', LEFT(N'Canje: ' + @nombre, 150), -@puntos, @ahora, @id_cliente, NULL);

        IF @canjes + 1 >= @cupos
            UPDATE PROMOCIONES SET estado = 'Agotada' WHERE id_promocion = @id_promocion;

        IF @tc = 0 COMMIT;
        SELECT @id_canje AS id_canje, @saldo - @puntos AS saldo, @cupos - @canjes - 1 AS cupos_disponibles,
               CASE WHEN @canjes + 1 >= @cupos THEN 'Agotada' ELSE 'Activa' END AS estado_promocion,
               @codigo AS codigo,
               (SELECT descuento FROM PROMOCIONES WHERE id_promocion = @id_promocion) AS descuento,
               @fin AS vence,
               (SELECT aplica_a FROM PROMOCIONES WHERE id_promocion = @id_promocion) AS aplica_a,
               (SELECT tope_descuento FROM PROMOCIONES WHERE id_promocion = @id_promocion) AS tope_descuento;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Canjes_Registrar;
        THROW;
    END CATCH
END
GO
