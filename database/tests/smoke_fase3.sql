-- =====================================================================
-- smoke_fase3.sql
-- Pruebas de humo de la fase 3 (comprobantes, importacion, activacion,
-- exportacion y reporte) contra los datos demo. Corre dentro de una
-- transaccion que se deshace al final.
-- Ejecutar: .\database\desplegar_local.ps1 -Recrear -Pruebas
-- =====================================================================
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @r TABLE (n INT IDENTITY, prueba NVARCHAR(300), ok BIT);
DECLARE @err INT, @txt NVARCHAR(400), @msg NVARCHAR(400);
DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
DECLARE @manana DATE = DATEADD(DAY, 1, @hoy);

BEGIN TRAN;

DECLARE @carlos INT = (SELECT id_cliente FROM CLIENTES WHERE dni = '74125896');
DECLARE @maria INT = (SELECT id_cliente FROM CLIENTES WHERE dni = '72845963');
DECLARE @oro INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Oro');
DECLARE @ruleta INT = (SELECT id_juego FROM JUEGOS WHERE nombre = 'Ruleta');
DECLARE @saldo0 INT = (SELECT SUM(puntos) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos);

-- ---------------------------------------------------------------- 2.1 comprobantes y puntos por consumo
CREATE TABLE #reg (id_comprobante INT, puntos INT, saldo INT);
INSERT #reg EXEC dbo.usp_Comprobantes_Registrar @carlos, N'Boleta', N'b001-000123', @hoy, 255.90;
INSERT @r SELECT N'2.1 S/ 255.90 abona 25 puntos y el saldo sube',
    CASE WHEN puntos = 25 AND saldo = @saldo0 + 25 THEN 1 ELSE 0 END FROM #reg;
INSERT @r SELECT N'2.1 el movimiento queda como "Consumo B001-000123" vinculado al comprobante',
    CASE WHEN COUNT(*) = 1 THEN 1 ELSE 0 END
    FROM MOVIMIENTOS_PUNTOS m INNER JOIN #reg g ON g.id_comprobante = m.COMPROBANTES_id_comprobante
    WHERE m.concepto = N'Consumo B001-000123' AND m.tipo_movimiento = 'Acumulacion' AND m.puntos = 25;

DELETE #reg;
INSERT #reg EXEC dbo.usp_Comprobantes_Registrar @carlos, N'Factura', N'F001-77', @hoy, 9.50;
INSERT @r SELECT N'2.1 S/ 9.50 se registra sin abonar puntos',
    CASE WHEN g.puntos = 0 AND NOT EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS m WHERE m.COMPROBANTES_id_comprobante = g.id_comprobante)
         THEN 1 ELSE 0 END FROM #reg g;

SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Registrar @maria, N'Boleta', N'B001-000123', @hoy, 50; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.1 numero repetido devuelve 50901', CASE WHEN @err = 50901 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Registrar @maria, N'Boleta', N'B001-000999', @manana, 50; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); SET @msg = ERROR_MESSAGE(); END CATCH
INSERT @r VALUES (N'2.1 fecha futura devuelve 50902 con su mensaje',
    CASE WHEN @err = 50902 AND @msg = N'La fecha de emisión no puede ser posterior a hoy' THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Registrar @maria, N'Boleta', N'B001-000998', @hoy, 0; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.1 total 0 devuelve 50903', CASE WHEN @err = 50903 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Registrar @maria, N'Boleta', N'B1-12', @hoy, 50; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.1 formato invalido devuelve 50904', CASE WHEN @err = 50904 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Registrar @maria, N'Ticket', N'T001-1', @hoy, 50; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.1 tipo invalido devuelve 50905', CASE WHEN @err = 50905 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Comprobantes_Registrar 99999, N'Boleta', N'B001-000997', @hoy, 50; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.1 cliente inexistente devuelve 50104', CASE WHEN @err = 50104 THEN 1 ELSE 0 END);

CREATE TABLE #lc (id_comprobante INT, tipo VARCHAR(20), numero VARCHAR(30), fecha_emision DATE, total DECIMAL(12, 2), puntos INT,
                  estado VARCHAR(20), motivo_anulacion NVARCHAR(300), fecha_anulacion DATETIME);
INSERT #lc EXEC dbo.usp_Comprobantes_ListarPorCliente @carlos;
INSERT @r SELECT N'2.1 la lista de Carlos trae sus comprobantes con los puntos de cada uno, del mas reciente al mas antiguo',
    CASE WHEN SUM(CASE WHEN numero = 'B001-000123' AND puntos = 25 THEN 1 ELSE 0 END) = 1
          AND SUM(CASE WHEN numero = 'F001-77' AND puntos = 0 THEN 1 ELSE 0 END) = 1
          AND MAX(fecha_emision) = (SELECT TOP 1 fecha_emision FROM #lc) THEN 1 ELSE 0 END FROM #lc;
INSERT @r SELECT N'2.1 los comprobantes anteriores a la fase 3 no generaron puntos retroactivos',
    CASE WHEN NOT EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS m INNER JOIN COMPROBANTES k ON k.id_comprobante = m.COMPROBANTES_id_comprobante
                          WHERE k.numero LIKE 'B001-00000%') THEN 1 ELSE 0 END;

-- ---------------------------------------------------------------- 2.2 importacion y activacion
CREATE TABLE #imp (resultado VARCHAR(20), id_cliente INT);
INSERT #imp EXEC dbo.usp_Clientes_ImportarFila N'40111222', N'Rosa', N'Vega Diaz', N'987111222', N'Rosa.Vega@correo.pe';
DECLARE @rosa INT = (SELECT id_cliente FROM #imp);
INSERT @r SELECT N'2.2 DNI nuevo: se crea el cliente', CASE WHEN resultado = 'Creado' AND id_cliente IS NOT NULL THEN 1 ELSE 0 END FROM #imp;
INSERT @r SELECT N'2.2 cliente importado con usuario Inactivo y sin hash valido',
    CASE WHEN u.estado = 'Inactivo' AND u.password_hash NOT LIKE '$2%' AND u.correo = 'rosa.vega@correo.pe' THEN 1 ELSE 0 END
    FROM CLIENTES c INNER JOIN USUARIOS u ON u.id_usuario = c.USUARIOS_id_usuario WHERE c.id_cliente = @rosa;
INSERT @r SELECT N'2.2 cliente importado con segmento Bronce y bono de bienvenida de 100',
    CASE WHEN (SELECT s.nombre FROM CLIENTE_SEGMENTO cs INNER JOIN SEGMENTOS s ON s.id_segmento = cs.SEGMENTOS_id_segmento
               WHERE cs.CLIENTES_id_cliente = @rosa AND cs.fecha_fin IS NULL) = 'Bronce'
          AND (SELECT SUM(puntos) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @rosa) = 100 THEN 1 ELSE 0 END;

DECLARE @saldo_c INT = (SELECT SUM(puntos) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos);
DECLARE @hash_c NVARCHAR(255) = (SELECT u.password_hash FROM CLIENTES c INNER JOIN USUARIOS u ON u.id_usuario = c.USUARIOS_id_usuario WHERE c.id_cliente = @carlos);
DELETE #imp;
INSERT #imp EXEC dbo.usp_Clientes_ImportarFila N'74125896', N'Carlos', N'Ramirez Torres', N'999000111', N'cliente1@atlanticcity.pe';
INSERT @r SELECT N'2.2 DNI existente: actualiza el telefono y conserva puntos, segmento y acceso',
    CASE WHEN i.resultado = 'Actualizado' AND c.telefono = '999000111' AND u.estado = 'Activo' AND u.password_hash = @hash_c
          AND (SELECT SUM(puntos) FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos) = @saldo_c THEN 1 ELSE 0 END
    FROM #imp i INNER JOIN CLIENTES c ON c.id_cliente = i.id_cliente INNER JOIN USUARIOS u ON u.id_usuario = c.USUARIOS_id_usuario;

SET @err = 0; BEGIN TRY EXEC dbo.usp_Clientes_ImportarFila N'40999888', N'X', N'Y', N'987000000', N'cliente2@atlanticcity.pe'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 correo de otro cliente devuelve 50102 y no crea nada',
    CASE WHEN @err = 50102 AND NOT EXISTS (SELECT 1 FROM CLIENTES WHERE dni = '40999888') THEN 1 ELSE 0 END);

CREATE TABLE #act (id_cliente INT, estado VARCHAR(20));
INSERT #act EXEC dbo.usp_Clientes_Activar @rosa, N'$2b$12$hashdeprueba';
INSERT @r SELECT N'2.2 activar deja al cliente importado Activo con su nueva contrasena',
    CASE WHEN u.estado = 'Activo' AND u.password_hash = N'$2b$12$hashdeprueba' THEN 1 ELSE 0 END
    FROM CLIENTES c INNER JOIN USUARIOS u ON u.id_usuario = c.USUARIOS_id_usuario WHERE c.id_cliente = @rosa;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Clientes_Activar @carlos, N'$2b$12$otro'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 activar a un cliente ya Activo devuelve 50105', CASE WHEN @err = 50105 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Clientes_Activar 99999, N'$2b$12$otro'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 activar un cliente inexistente devuelve 50104', CASE WHEN @err = 50104 THEN 1 ELSE 0 END);

CREATE TABLE #perfil (id_cliente INT, dni VARCHAR(15), nombres VARCHAR(80), apellidos VARCHAR(100), telefono VARCHAR(20),
    correo VARCHAR(100), fecha_registro DATE, id_usuario INT, estado VARCHAR(20), segmento VARCHAR(50), saldo INT,
    id_referente INT, dni_referente VARCHAR(15), nombre_referente VARCHAR(200));
INSERT #perfil EXEC dbo.usp_Clientes_ObtenerPerfil @rosa;
INSERT @r SELECT N'2.2 el perfil informa el estado del usuario', CASE WHEN estado = 'Activo' THEN 1 ELSE 0 END FROM #perfil;

-- ---------------------------------------------------------------- 2.3 exportacion
CREATE TABLE #ec (dni VARCHAR(15), nombres VARCHAR(80), apellidos VARCHAR(100), telefono VARCHAR(20), correo VARCHAR(100),
    segmento VARCHAR(50), fecha_registro DATE, saldo_puntos INT);
INSERT #ec EXEC dbo.usp_Exportacion_Clientes;
INSERT @r SELECT N'2.3 exportacion de clientes: todos, con segmento vigente y saldo',
    CASE WHEN COUNT(*) = (SELECT COUNT(*) FROM CLIENTES)
          AND SUM(CASE WHEN dni = '74125896' AND segmento = 'Oro' AND saldo_puntos = @saldo_c THEN 1 ELSE 0 END) = 1
          AND SUM(CASE WHEN dni = '72845963' AND segmento = 'Plata' THEN 1 ELSE 0 END) = 1 THEN 1 ELSE 0 END FROM #ec;

CREATE TABLE #ep (codigo VARCHAR(20), nombre VARCHAR(100), estado VARCHAR(20), descuento DECIMAL(5, 2), puntos_requeridos INT,
    cupos INT, cupos_disponibles INT, fecha_inicio DATE, fecha_fin DATE, segmentos NVARCHAR(200));
INSERT #ep EXEC dbo.usp_Exportacion_Promociones;
INSERT @r SELECT N'2.3 exportacion de promociones: todas, con segmentos separados por "|"',
    CASE WHEN COUNT(*) = (SELECT COUNT(*) FROM PROMOCIONES)
          AND SUM(CASE WHEN codigo = 'PROMO004' AND segmentos = N'Oro|VIP' AND estado = 'Borrador' THEN 1 ELSE 0 END) = 1
          THEN 1 ELSE 0 END FROM #ep;

-- ---------------------------------------------------------------- 2.4 reporte de clientes mas activos
CREATE TABLE #rep (posicion INT, id_cliente INT, nombres VARCHAR(80), apellidos VARCHAR(100), id_segmento INT, segmento VARCHAR(50),
    visitas INT, puntos INT, id_juego INT, juego VARCHAR(50), gasto DECIMAL(14, 2), total INT);
DECLARE @d90 DATE = DATEADD(DAY, -90, @hoy);
INSERT #rep EXEC dbo.usp_Reportes_ClientesActivos @d90, @hoy;
INSERT @r SELECT N'2.4 ultimos 90 dias: Carlos primero (mas visitas), con Ruleta y el gasto del periodo',
    CASE WHEN id_cliente = @carlos AND juego = 'Ruleta' AND visitas >= 10 AND gasto >= 255.90 AND segmento = 'Oro' THEN 1 ELSE 0 END
    FROM #rep WHERE posicion = 1;
INSERT @r SELECT N'2.4 el reporte solo incluye clientes con visitas en el periodo',
    CASE WHEN MIN(visitas) > 0 AND NOT EXISTS (SELECT 1 FROM #rep WHERE id_cliente = @rosa) THEN 1 ELSE 0 END FROM #rep;

DELETE #rep;
INSERT #rep EXEC dbo.usp_Reportes_ClientesActivos @d90, @hoy, @oro;
INSERT @r SELECT N'2.4 filtro por segmento Oro', CASE WHEN COUNT(*) >= 1 AND MIN(segmento) = 'Oro' AND MAX(segmento) = 'Oro' THEN 1 ELSE 0 END FROM #rep;

DELETE #rep;
INSERT #rep EXEC dbo.usp_Reportes_ClientesActivos @d90, @hoy, NULL, @ruleta;
INSERT @r SELECT N'2.4 filtro por Ruleta: solo visitas y puntos de visitas a Ruleta',
    CASE WHEN COUNT(*) >= 1 AND MAX(juego) = 'Ruleta' AND MIN(juego) = 'Ruleta'
          AND MAX(CASE WHEN id_cliente = @carlos THEN visitas END) = (
              SELECT COUNT(*) FROM VISITAS WHERE CLIENTES_id_cliente = @carlos AND estado = 'Finalizada'
                 AND JUEGOS_id_juego = @ruleta AND fecha_visita >= @d90 AND fecha_visita < DATEADD(DAY, 1, @hoy))
          AND MAX(CASE WHEN id_cliente = @carlos THEN puntos END) = ISNULL((
              SELECT SUM(m.puntos) FROM MOVIMIENTOS_PUNTOS m INNER JOIN VISITAS v ON v.id_visita = m.VISITAS_id_visita
              WHERE m.CLIENTES_id_cliente = @carlos AND v.JUEGOS_id_juego = @ruleta AND v.estado = 'Finalizada'
                AND m.fecha >= @d90 AND v.fecha_visita >= @d90), 0)
         THEN 1 ELSE 0 END FROM #rep;

-- Empate en visitas: gana quien tiene mas puntos
INSERT INTO VISITAS (fecha_visita, estado, CLIENTES_id_cliente, JUEGOS_id_juego)
SELECT DATEADD(HOUR, 12, CAST(@hoy AS DATETIME)), 'Finalizada', @rosa, @ruleta;
INSERT INTO VISITAS (fecha_visita, estado, CLIENTES_id_cliente, JUEGOS_id_juego)
SELECT DATEADD(HOUR, 13, CAST(@hoy AS DATETIME)), 'Finalizada', @rosa, @ruleta;
DECLARE @nuevo2 INT;
DELETE #imp;
INSERT #imp EXEC dbo.usp_Clientes_ImportarFila N'40222333', N'Ana', N'Zapata', N'987222333', N'ana.zapata@correo.pe';
SET @nuevo2 = (SELECT id_cliente FROM #imp);
INSERT INTO VISITAS (fecha_visita, estado, CLIENTES_id_cliente, JUEGOS_id_juego)
VALUES (DATEADD(HOUR, 12, CAST(@hoy AS DATETIME)), 'Finalizada', @nuevo2, @ruleta),
       (DATEADD(HOUR, 14, CAST(@hoy AS DATETIME)), 'Finalizada', @nuevo2, @ruleta);
DECLARE @d1 DATE = @hoy;
DELETE #reg;
INSERT #reg EXEC dbo.usp_Comprobantes_Registrar @nuevo2, N'Boleta', N'B009-1', @hoy, 100;
DELETE #rep;
INSERT #rep EXEC dbo.usp_Reportes_ClientesActivos @d1, @hoy;
INSERT @r SELECT N'2.4 con las mismas visitas, Ana (110 pts) queda antes que Rosa (100 pts)',
    CASE WHEN (SELECT posicion FROM #rep WHERE id_cliente = @nuevo2) < (SELECT posicion FROM #rep WHERE id_cliente = @rosa)
          AND (SELECT visitas FROM #rep WHERE id_cliente = @nuevo2) = (SELECT visitas FROM #rep WHERE id_cliente = @rosa)
         THEN 1 ELSE 0 END;

DELETE #rep;
INSERT #rep EXEC dbo.usp_Reportes_ClientesActivos @d90, @hoy, NULL, NULL, 1, 1;
INSERT @r SELECT N'2.4 paginacion: una fila por pagina y el total de clientes', CASE WHEN COUNT(*) = 1 AND MAX(total) >= 3 THEN 1 ELSE 0 END FROM #rep;

DECLARE @lejos DATE = DATEADD(YEAR, -5, @hoy), @lejos2 DATE = DATEADD(DAY, 10, DATEADD(YEAR, -5, @hoy));
DELETE #rep;
INSERT #rep EXEC dbo.usp_Reportes_ClientesActivos @lejos, @lejos2;
INSERT @r SELECT N'2.4 periodo sin actividad devuelve 0 filas', CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END FROM #rep;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Reportes_ClientesActivos @hoy, @d90; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.4 fecha inicial posterior a la final devuelve 50921', CASE WHEN @err = 50921 THEN 1 ELSE 0 END);

-- ---------------------------------------------------------------- fin
ROLLBACK;

SELECT n, CASE ok WHEN 1 THEN 'OK   ' ELSE 'FALLA' END AS resultado, prueba FROM @r ORDER BY n;
DECLARE @fallas INT = (SELECT COUNT(*) FROM @r WHERE ok = 0);
IF @fallas > 0
BEGIN
    SET @txt = CONCAT(N'Pruebas de humo fase 3: ', @fallas, N' falla(s).');
    THROW 59999, @txt, 1;
END
DECLARE @total INT = (SELECT COUNT(*) FROM @r);
PRINT CONCAT(N'Pruebas de humo fase 3: ', @total, N' OK.');
