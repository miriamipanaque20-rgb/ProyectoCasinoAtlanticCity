-- =====================================================================
-- smoke_codigo_canje.sql
-- Pruebas de humo del codigo unico de canje (cambio OpenSpec `codigo-canje`).
-- Crea su propia promocion dentro de una transaccion que se deshace al final.
-- Ejecutar: .\database\desplegar_local.ps1 -Recrear -Pruebas
-- =====================================================================
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @r TABLE (n INT IDENTITY, prueba NVARCHAR(300), ok BIT);
DECLARE @err INT, @txt NVARCHAR(400), @msg NVARCHAR(400);
DECLARE @hoy DATE = CAST(GETDATE() AS DATE);

BEGIN TRAN;

DECLARE @carlos INT = (SELECT id_cliente FROM CLIENTES WHERE dni = '74125896');
DECLARE @maria INT = (SELECT id_cliente FROM CLIENTES WHERE dni = '72845963');

-- Promocion de prueba: activa, 0 puntos, para Oro y Plata (Carlos es Oro y Maria es Plata)
INSERT INTO PROMOCIONES (codigo, nombre, descuento, descripcion, puntos_requeridos, cupos, fecha_inicio, fecha_fin, estado)
VALUES ('SMKCOD', N'Smoke codigo', 20, N'Prueba', 0, 10, DATEADD(DAY, -5, @hoy), DATEADD(DAY, 10, @hoy), 'Activa');
DECLARE @p INT = SCOPE_IDENTITY();
INSERT INTO PROMOCION_SEGMENTO (PROMOCIONES_id_promocion, SEGMENTOS_id_segmento)
SELECT @p, id_segmento FROM SEGMENTOS WHERE nombre IN ('Oro', 'Plata');

CREATE TABLE #canje (id_canje INT, saldo INT, cupos_disponibles INT, estado_promocion VARCHAR(20),
                     codigo VARCHAR(12), descuento DECIMAL(5, 2), vence DATE, aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2));
INSERT #canje EXEC dbo.usp_Canjes_Registrar @carlos, @p;
DECLARE @cod_carlos VARCHAR(12) = (SELECT codigo FROM #canje);
INSERT @r SELECT N'1.2 el canje devuelve el codigo con formato AC-XXXX-XXXX, el descuento y el vencimiento',
    CASE WHEN codigo LIKE 'AC-[2-9A-Z][2-9A-Z][2-9A-Z][2-9A-Z]-[2-9A-Z][2-9A-Z][2-9A-Z][2-9A-Z]'
              AND descuento = 20 AND vence = DATEADD(DAY, 10, @hoy) THEN 1 ELSE 0 END FROM #canje;
INSERT @r SELECT N'1.2 el codigo no usa caracteres que se confunden (0, O, 1, I, L)',
    CASE WHEN SUBSTRING(@cod_carlos, 4, 9) NOT LIKE '%[01OIL]%' THEN 1 ELSE 0 END;
INSERT @r SELECT N'1.2 el codigo queda guardado en el canje',
    CASE WHEN EXISTS (SELECT 1 FROM CANJES_PROMOCIONES WHERE codigo = @cod_carlos AND CLIENTES_id_cliente = @carlos
                      AND PROMOCIONES_id_promocion = @p AND fecha_uso IS NULL) THEN 1 ELSE 0 END;

DELETE #canje;
INSERT #canje EXEC dbo.usp_Canjes_Registrar @maria, @p;
DECLARE @cod_maria VARCHAR(12) = (SELECT codigo FROM #canje);
INSERT @r VALUES (N'1.2 dos clientes reciben codigos distintos', CASE WHEN @cod_maria <> @cod_carlos THEN 1 ELSE 0 END);

-- Mis codigos
CREATE TABLE #lc (id_canje INT, codigo VARCHAR(12), fecha_canje DATETIME, fecha_uso DATETIME, id_promocion INT,
                  codigo_promocion VARCHAR(20), promocion NVARCHAR(100), descuento DECIMAL(5, 2), vence DATE, estado_codigo VARCHAR(20), aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2));
INSERT #lc EXEC dbo.usp_Canjes_ListarPorCliente @carlos;
INSERT @r SELECT N'1.2 Mis codigos: el canje nuevo aparece primero y Disponible',
    CASE WHEN codigo = @cod_carlos AND estado_codigo = 'Disponible' AND descuento = 20 THEN 1 ELSE 0 END
    FROM (SELECT TOP 1 * FROM #lc) x;
INSERT @r SELECT N'1.2 Mis codigos: el canje anterior al codigo aparece Usado y sin codigo',
    CASE WHEN EXISTS (SELECT 1 FROM #lc WHERE codigo IS NULL AND estado_codigo = 'Usado') THEN 1 ELSE 0 END;
INSERT @r SELECT N'1.2 Mis codigos: solo trae canjes del cliente',
    CASE WHEN NOT EXISTS (SELECT 1 FROM #lc WHERE codigo = @cod_maria) THEN 1 ELSE 0 END;

-- Consulta de la caja
CREATE TABLE #cc (codigo VARCHAR(12), fecha_canje DATETIME, fecha_uso DATETIME, referencia_uso NVARCHAR(100),
                  codigo_promocion VARCHAR(20), promocion NVARCHAR(100), descuento DECIMAL(5, 2), vence DATE,
                  cliente NVARCHAR(200), dni VARCHAR(15), estado_codigo VARCHAR(20), aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2));
INSERT #cc EXEC dbo.usp_Canjes_ConsultarCodigo @cod_carlos;
INSERT @r SELECT N'1.2 la caja consulta el codigo: Disponible, 20 %, cliente y DNI',
    CASE WHEN estado_codigo = 'Disponible' AND descuento = 20 AND dni = '74125896' AND cliente LIKE 'Carlos%' THEN 1 ELSE 0 END FROM #cc;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_ConsultarCodigo 'AC-ZZZZ-ZZZZ'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.2 codigo inexistente devuelve 50708', CASE WHEN @err = 50708 THEN 1 ELSE 0 END);

-- Uso por la caja
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_UsarCodigo @cod_carlos, N'   '; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.2 usar sin referencia devuelve 50712 y no cambia nada',
    CASE WHEN @err = 50712 AND (SELECT fecha_uso FROM CANJES_PROMOCIONES WHERE codigo = @cod_carlos) IS NULL THEN 1 ELSE 0 END);
DELETE #cc;
INSERT #cc EXEC dbo.usp_Canjes_UsarCodigo @cod_carlos, N'Ticket 000123';
INSERT @r SELECT N'1.2 usar el codigo lo deja Usado con fecha y referencia',
    CASE WHEN estado_codigo = 'Usado' AND fecha_uso IS NOT NULL AND referencia_uso = N'Ticket 000123' THEN 1 ELSE 0 END FROM #cc;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_UsarCodigo @cod_carlos, N'Ticket 000124'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
INSERT @r VALUES (N'1.2 segundo uso devuelve 50709 "Este codigo ya fue usado" y conserva la primera referencia',
    CASE WHEN @err = 50709 AND @msg = N'Este código ya fue usado'
          AND (SELECT referencia_uso FROM CANJES_PROMOCIONES WHERE codigo = @cod_carlos) = N'Ticket 000123' THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_UsarCodigo 'AC-ZZZZ-ZZZZ', N'Ticket'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.2 usar un codigo inexistente devuelve 50708', CASE WHEN @err = 50708 THEN 1 ELSE 0 END);
DELETE #lc;
INSERT #lc EXEC dbo.usp_Canjes_ListarPorCliente @carlos;
INSERT @r SELECT N'1.2 el cliente ve su codigo como Usado',
    CASE WHEN estado_codigo = 'Usado' AND fecha_uso IS NOT NULL THEN 1 ELSE 0 END FROM #lc WHERE codigo = @cod_carlos;

-- Vencimiento: la promocion termino ayer y el codigo de Maria no se uso
UPDATE PROMOCIONES SET fecha_inicio = DATEADD(DAY, -20, @hoy), fecha_fin = DATEADD(DAY, -1, @hoy) WHERE id_promocion = @p;
DELETE #lc;
INSERT #lc EXEC dbo.usp_Canjes_ListarPorCliente @maria;
INSERT @r SELECT N'1.2 codigo no usado de una promocion terminada queda Vencido',
    CASE WHEN estado_codigo = 'Vencido' THEN 1 ELSE 0 END FROM #lc WHERE codigo = @cod_maria;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Canjes_UsarCodigo @cod_maria, N'Ticket 1'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.2 usar un codigo vencido devuelve 50710 y no lo marca',
    CASE WHEN @err = 50710 AND (SELECT fecha_uso FROM CANJES_PROMOCIONES WHERE codigo = @cod_maria) IS NULL THEN 1 ELSE 0 END);
DELETE #lc;
INSERT #lc EXEC dbo.usp_Canjes_ListarPorCliente @carlos;
INSERT @r SELECT N'1.2 un codigo usado sigue Usado aunque la promocion termine',
    CASE WHEN estado_codigo = 'Usado' THEN 1 ELSE 0 END FROM #lc WHERE codigo = @cod_carlos;

-- La base impide codigos repetidos o con otro formato
SET @err = 0;
BEGIN TRY UPDATE CANJES_PROMOCIONES SET codigo = @cod_carlos WHERE codigo = @cod_maria; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.1 el indice unico impide repetir un codigo', CASE WHEN @err IN (2601, 2627) THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY UPDATE CANJES_PROMOCIONES SET codigo = 'XX-1234' WHERE codigo = @cod_maria; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.1 el CHECK impide un codigo con otro formato', CASE WHEN @err = 547 THEN 1 ELSE 0 END);

-- ---------------------------------------------------------------- fin
ROLLBACK;

SELECT n, CASE ok WHEN 1 THEN 'OK   ' ELSE 'FALLA' END AS resultado, prueba FROM @r ORDER BY n;
DECLARE @fallas INT = (SELECT COUNT(*) FROM @r WHERE ok = 0);
IF @fallas > 0
BEGIN
    SET @txt = CONCAT(N'Pruebas de humo codigo de canje: ', @fallas, N' falla(s).');
    THROW 59999, @txt, 1;
END
DECLARE @total INT = (SELECT COUNT(*) FROM @r);
PRINT CONCAT(N'Pruebas de humo codigo de canje: ', @total, N' OK.');
