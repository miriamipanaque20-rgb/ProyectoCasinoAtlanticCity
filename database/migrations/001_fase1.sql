-- =====================================================================
-- 001_fase1.sql
-- Cambios de esquema de la fase 1 (portal del cliente y atencion).
-- Idempotente: se puede ejecutar mas de una vez.
-- =====================================================================
SET NOCOUNT ON;
GO

-- ---------------------------------------------------------------------
-- 0. Verificacion previa: si la base ya tiene datos con estados o tipos
--    fuera del catalogo de la fase 1, se detiene sin cambiar nada.
-- ---------------------------------------------------------------------
IF EXISTS (SELECT 1 FROM USUARIOS WHERE estado NOT IN ('Activo', 'Inactivo'))
   OR EXISTS (SELECT 1 FROM INCIDENCIAS WHERE estado NOT IN ('Pendiente', 'En proceso', 'Resuelta'))
   OR EXISTS (SELECT 1 FROM INCIDENCIAS WHERE tipo NOT IN ('Queja', 'Solicitud', 'Problema'))
   OR EXISTS (SELECT 1 FROM INCIDENCIAS WHERE estado = 'Resuelta' AND (respuesta_solucion IS NULL OR fecha_cierre IS NULL))
   OR EXISTS (SELECT 1 FROM VISITAS WHERE estado <> 'Finalizada')
   OR EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS WHERE tipo_movimiento NOT IN ('Acumulacion', 'Canje'))
BEGIN
    THROW 50001, 'La base tiene estados o tipos fuera del catalogo de la fase 1. Corrijalos antes de aplicar 001_fase1.sql.', 1;
END
GO

-- ---------------------------------------------------------------------
-- 1. Cliente referente (RF01 - referidos)
-- ---------------------------------------------------------------------
IF COL_LENGTH('dbo.CLIENTES', 'CLIENTES_id_referente') IS NULL
    ALTER TABLE CLIENTES ADD CLIENTES_id_referente INTEGER NULL;
GO

IF OBJECT_ID('CLIENTES_REFERENTE_FK', 'F') IS NULL
    ALTER TABLE CLIENTES ADD CONSTRAINT CLIENTES_REFERENTE_FK
        FOREIGN KEY (CLIENTES_id_referente) REFERENCES CLIENTES (id_cliente);
GO

IF OBJECT_ID('CK_CLIENTES_REFERENTE_DISTINTO', 'C') IS NULL
    ALTER TABLE CLIENTES ADD CONSTRAINT CK_CLIENTES_REFERENTE_DISTINTO
        CHECK (CLIENTES_id_referente IS NULL OR CLIENTES_id_referente <> id_cliente);
GO

-- ---------------------------------------------------------------------
-- 2. Catalogos de estados y tipos usados en la fase 1
-- ---------------------------------------------------------------------
IF OBJECT_ID('CK_USUARIOS_ESTADO', 'C') IS NULL
    ALTER TABLE USUARIOS ADD CONSTRAINT CK_USUARIOS_ESTADO
        CHECK (estado IN ('Activo', 'Inactivo'));
GO

IF OBJECT_ID('CK_INCIDENCIAS_ESTADO', 'C') IS NULL
    ALTER TABLE INCIDENCIAS ADD CONSTRAINT CK_INCIDENCIAS_ESTADO
        CHECK (estado IN ('Pendiente', 'En proceso', 'Resuelta'));
GO

IF OBJECT_ID('CK_INCIDENCIAS_TIPO', 'C') IS NULL
    ALTER TABLE INCIDENCIAS ADD CONSTRAINT CK_INCIDENCIAS_TIPO
        CHECK (tipo IN ('Queja', 'Solicitud', 'Problema'));
GO

-- Un caso resuelto siempre tiene solucion y fecha de cierre (Anexo 6.4)
IF OBJECT_ID('CK_INCIDENCIAS_RESUELTA', 'C') IS NULL
    ALTER TABLE INCIDENCIAS ADD CONSTRAINT CK_INCIDENCIAS_RESUELTA
        CHECK (estado <> 'Resuelta' OR (respuesta_solucion IS NOT NULL AND fecha_cierre IS NOT NULL));
GO

IF OBJECT_ID('CK_VISITAS_ESTADO', 'C') IS NULL
    ALTER TABLE VISITAS ADD CONSTRAINT CK_VISITAS_ESTADO
        CHECK (estado IN ('Finalizada'));
GO

IF OBJECT_ID('CK_MOVIMIENTOS_TIPO', 'C') IS NULL
    ALTER TABLE MOVIMIENTOS_PUNTOS ADD CONSTRAINT CK_MOVIMIENTOS_TIPO
        CHECK (tipo_movimiento IN ('Acumulacion', 'Canje'));
GO

-- ---------------------------------------------------------------------
-- 3. Secuencia del numero de caso (AC-####)
--    Empieza despues del numero mas alto existente. Despues de cargar
--    datos (seeds o importaciones) se resincroniza con
--    database/seeds/900_sincronizar_secuencias.sql.
-- ---------------------------------------------------------------------
IF OBJECT_ID('dbo.SEQ_NUMERO_CASO', 'SO') IS NULL
BEGIN
    DECLARE @inicio BIGINT = 1 + ISNULL(
        (SELECT MAX(TRY_CAST(SUBSTRING(numero_caso, 4, 20) AS BIGINT))
         FROM INCIDENCIAS WHERE numero_caso LIKE 'AC-%'), 0);
    DECLARE @sql NVARCHAR(300) =
        N'CREATE SEQUENCE dbo.SEQ_NUMERO_CASO AS BIGINT START WITH '
        + CAST(@inicio AS NVARCHAR(20)) + N' INCREMENT BY 1 NO CACHE;';
    EXEC sp_executesql @sql;
END
GO
