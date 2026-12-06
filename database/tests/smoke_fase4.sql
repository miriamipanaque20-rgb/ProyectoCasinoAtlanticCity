-- =====================================================================
-- smoke_fase4.sql
-- Pruebas de humo de la fase 4 (reporte de desempeno de promociones).
-- Crea sus propias promociones y canjes dentro de una transaccion que se
-- deshace al final. Ejecutar: .\database\desplegar_local.ps1 -Recrear -Pruebas
-- =====================================================================
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @r TABLE (n INT IDENTITY, prueba NVARCHAR(300), ok BIT);
DECLARE @err INT, @txt NVARCHAR(400);
DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
DECLARE @d90 DATE = DATEADD(DAY, -90, @hoy);

BEGIN TRAN;

DECLARE @oro INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Oro');
DECLARE @plata INT = (SELECT id_segmento FROM SEGMENTOS WHERE nombre = 'Plata');

-- A: 100 cupos, 500 puntos, 3 canjes en el periodo y 1 antes del periodo (4 en total)
INSERT INTO PROMOCIONES (codigo, nombre, descuento, descripcion, puntos_requeridos, cupos, fecha_inicio, fecha_fin, estado)
VALUES ('SMK4A', N'Smoke A', 10, N'A', 500, 100, DATEADD(DAY, -200, @hoy), DATEADD(DAY, 30, @hoy), 'Activa');
DECLARE @a INT = SCOPE_IDENTITY();
-- B: activa en el periodo, sin canjes, asignada solo a Plata
INSERT INTO PROMOCIONES (codigo, nombre, descuento, descripcion, puntos_requeridos, cupos, fecha_inicio, fecha_fin, estado)
VALUES ('SMK4B', N'Smoke B', 10, N'B', 100, 10, DATEADD(DAY, -10, @hoy), DATEADD(DAY, 10, @hoy), 'Activa');
DECLARE @b INT = SCOPE_IDENTITY();
-- C: termino antes del periodo
INSERT INTO PROMOCIONES (codigo, nombre, descuento, descripcion, puntos_requeridos, cupos, fecha_inicio, fecha_fin, estado)
VALUES ('SMK4C', N'Smoke C', 10, N'C', 100, 10, DATEADD(DAY, -300, @hoy), DATEADD(DAY, -100, @hoy), 'Finalizada');
DECLARE @c INT = SCOPE_IDENTITY();

INSERT INTO PROMOCION_SEGMENTO (PROMOCIONES_id_promocion, SEGMENTOS_id_segmento)
VALUES (@a, @oro), (@a, @plata), (@b, @plata), (@c, @oro);

-- Un canje por cliente y promocion (indice unico): se crean 4 clientes de prueba
DECLARE @i INT = 1, @id_cli INT, @id_usu INT;
WHILE @i <= 4
BEGIN
    INSERT INTO USUARIOS (correo, password_hash, estado, ROLES_id_rol)
    SELECT CONCAT('smk4_', @i, '@x.pe'), '!', 'Inactivo', id_rol FROM ROLES WHERE nombre = 'Cliente';
    SET @id_usu = SCOPE_IDENTITY();
    INSERT INTO CLIENTES (dni, nombres, apellidos, telefono, fecha_registro, USUARIOS_id_usuario)
    VALUES (CONCAT('9900000', @i), 'Smk', 'Cuatro', '999', @hoy, @id_usu);
    SET @id_cli = SCOPE_IDENTITY();
    INSERT INTO CANJES_PROMOCIONES (fecha_canje, estado, CLIENTES_id_cliente, PROMOCIONES_id_promocion)
    VALUES (CASE WHEN @i = 4 THEN DATEADD(DAY, -150, GETDATE()) ELSE DATEADD(DAY, -@i, GETDATE()) END,
            'Completado', @id_cli, @a);
    SET @i += 1;
END

CREATE TABLE #rp (id_promocion INT, codigo VARCHAR(20), nombre VARCHAR(100), estado VARCHAR(20), fecha_inicio DATE,
    fecha_fin DATE, puntos_requeridos INT, cupos INT, segmentos NVARCHAR(200), canjes_periodo INT, puntos_canjeados INT,
    cupos_usados INT, porcentaje_uso DECIMAL(5, 1), total INT, pos INT IDENTITY);

INSERT #rp (id_promocion, codigo, nombre, estado, fecha_inicio, fecha_fin, puntos_requeridos, cupos, segmentos,
            canjes_periodo, puntos_canjeados, cupos_usados, porcentaje_uso, total)
EXEC dbo.usp_Reportes_Promociones @d90, @hoy;
INSERT @r SELECT N'1.1 A: 3 canjes en el periodo, 1,500 puntos y 4 de 100 cupos (4.0 %)',
    CASE WHEN canjes_periodo = 3 AND puntos_canjeados = 1500 AND cupos_usados = 4 AND cupos = 100
              AND porcentaje_uso = 4.0 AND segmentos = N'Plata, Oro' THEN 1 ELSE 0 END
    FROM #rp WHERE id_promocion = @a;
INSERT @r SELECT N'1.1 B: vigente sin canjes aparece con 0 canjes y 0 puntos',
    CASE WHEN canjes_periodo = 0 AND puntos_canjeados = 0 AND cupos_usados = 0 THEN 1 ELSE 0 END
    FROM #rp WHERE id_promocion = @b;
INSERT @r SELECT N'1.1 C: promocion que termino antes del periodo no aparece',
    CASE WHEN NOT EXISTS (SELECT 1 FROM #rp WHERE id_promocion = @c) THEN 1 ELSE 0 END;
INSERT @r SELECT N'1.1 orden: A (3 canjes) antes que B (0 canjes)',
    CASE WHEN (SELECT pos FROM #rp WHERE id_promocion = @a) < (SELECT pos FROM #rp WHERE id_promocion = @b) THEN 1 ELSE 0 END;
INSERT @r SELECT N'1.1 orden por canjes del periodo, de mayor a menor en todo el reporte',
    CASE WHEN NOT EXISTS (SELECT 1 FROM #rp x JOIN #rp y ON x.pos < y.pos WHERE x.canjes_periodo < y.canjes_periodo)
         THEN 1 ELSE 0 END;

TRUNCATE TABLE #rp;
INSERT #rp (id_promocion, codigo, nombre, estado, fecha_inicio, fecha_fin, puntos_requeridos, cupos, segmentos,
            canjes_periodo, puntos_canjeados, cupos_usados, porcentaje_uso, total)
EXEC dbo.usp_Reportes_Promociones @d90, @hoy, 'Activa', @plata;
INSERT @r SELECT N'1.1 filtro Activa + Plata: incluye A (Plata y Oro) y B, solo activas',
    CASE WHEN SUM(CASE WHEN id_promocion IN (@a, @b) THEN 1 ELSE 0 END) = 2
          AND MIN(estado) = 'Activa' AND MAX(estado) = 'Activa' THEN 1 ELSE 0 END FROM #rp;

TRUNCATE TABLE #rp;
INSERT #rp (id_promocion, codigo, nombre, estado, fecha_inicio, fecha_fin, puntos_requeridos, cupos, segmentos,
            canjes_periodo, puntos_canjeados, cupos_usados, porcentaje_uso, total)
EXEC dbo.usp_Reportes_Promociones @d90, @hoy, NULL, @oro;
INSERT @r SELECT N'1.1 filtro por nivel Oro: incluye A y excluye B',
    CASE WHEN EXISTS (SELECT 1 FROM #rp WHERE id_promocion = @a)
          AND NOT EXISTS (SELECT 1 FROM #rp WHERE id_promocion = @b) THEN 1 ELSE 0 END;

TRUNCATE TABLE #rp;
INSERT #rp (id_promocion, codigo, nombre, estado, fecha_inicio, fecha_fin, puntos_requeridos, cupos, segmentos,
            canjes_periodo, puntos_canjeados, cupos_usados, porcentaje_uso, total)
EXEC dbo.usp_Reportes_Promociones @d90, @hoy, 'Borrador';
INSERT @r SELECT N'1.1 filtro por estado Borrador: solo borradores',
    CASE WHEN NOT EXISTS (SELECT 1 FROM #rp WHERE estado <> 'Borrador') THEN 1 ELSE 0 END;

TRUNCATE TABLE #rp;
INSERT #rp (id_promocion, codigo, nombre, estado, fecha_inicio, fecha_fin, puntos_requeridos, cupos, segmentos,
            canjes_periodo, puntos_canjeados, cupos_usados, porcentaje_uso, total)
EXEC dbo.usp_Reportes_Promociones @d90, @hoy, NULL, NULL, 1, 1;
INSERT @r SELECT N'1.1 paginacion: una fila por pagina y el total', CASE WHEN COUNT(*) = 1 AND MAX(total) >= 2 THEN 1 ELSE 0 END FROM #rp;

DECLARE @lejos DATE = DATEADD(YEAR, -10, @hoy);
DECLARE @lejos2 DATE = DATEADD(DAY, 5, @lejos);
TRUNCATE TABLE #rp;
INSERT #rp (id_promocion, codigo, nombre, estado, fecha_inicio, fecha_fin, puntos_requeridos, cupos, segmentos,
            canjes_periodo, puntos_canjeados, cupos_usados, porcentaje_uso, total)
EXEC dbo.usp_Reportes_Promociones @lejos, @lejos2;
INSERT @r SELECT N'1.1 periodo sin promociones devuelve 0 filas', CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END FROM #rp;

SET @err = 0;
BEGIN TRY EXEC dbo.usp_Reportes_Promociones @hoy, @d90; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.1 periodo invertido devuelve 50922', CASE WHEN @err = 50922 THEN 1 ELSE 0 END);

-- ---------------------------------------------------------------- fin
ROLLBACK;

SELECT n, CASE ok WHEN 1 THEN 'OK   ' ELSE 'FALLA' END AS resultado, prueba FROM @r ORDER BY n;
DECLARE @fallas INT = (SELECT COUNT(*) FROM @r WHERE ok = 0);
IF @fallas > 0
BEGIN
    SET @txt = CONCAT(N'Pruebas de humo fase 4: ', @fallas, N' falla(s).');
    THROW 59999, @txt, 1;
END
DECLARE @total INT = (SELECT COUNT(*) FROM @r);
PRINT CONCAT(N'Pruebas de humo fase 4: ', @total, N' OK.');
