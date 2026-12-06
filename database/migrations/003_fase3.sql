-- =====================================================================
-- 003_fase3.sql
-- Cambios de esquema de la fase 3 (comprobantes y puntos por consumo).
-- Idempotente: se puede ejecutar mas de una vez.
-- =====================================================================
SET NOCOUNT ON;
GO

-- ---------------------------------------------------------------------
-- 0. Verificacion previa: datos que impedirian aplicar las reglas nuevas.
-- ---------------------------------------------------------------------
IF EXISTS (SELECT 1 FROM COMPROBANTES WHERE tipo NOT IN ('Boleta', 'Factura') OR total <= 0)
   OR EXISTS (SELECT 1 FROM COMPROBANTES GROUP BY tipo, numero HAVING COUNT(*) > 1)
BEGIN
    THROW 50003, 'La base tiene comprobantes fuera de las reglas de la fase 3 (tipo, total o numero repetido). Corrijalos antes de aplicar 003_fase3.sql.', 1;
END
GO

-- ---------------------------------------------------------------------
-- 1. Comprobantes: tipo, total y numero unico por tipo
-- ---------------------------------------------------------------------
IF OBJECT_ID('CK_COMPROBANTES_TIPO', 'C') IS NULL
    ALTER TABLE COMPROBANTES ADD CONSTRAINT CK_COMPROBANTES_TIPO CHECK (tipo IN ('Boleta', 'Factura'));
GO

IF OBJECT_ID('CK_COMPROBANTES_TOTAL', 'C') IS NULL
    ALTER TABLE COMPROBANTES ADD CONSTRAINT CK_COMPROBANTES_TOTAL CHECK (total > 0);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UQ_COMPROBANTES_TIPO_NUMERO')
    CREATE UNIQUE NONCLUSTERED INDEX UQ_COMPROBANTES_TIPO_NUMERO ON COMPROBANTES (tipo, numero);
GO

-- ---------------------------------------------------------------------
-- 2. Movimientos de puntos: vinculo con el comprobante que los origina
--    (Anexo 6.2, +1 por cada S/ 10). Un movimiento por comprobante.
-- ---------------------------------------------------------------------
IF COL_LENGTH('dbo.MOVIMIENTOS_PUNTOS', 'COMPROBANTES_id_comprobante') IS NULL
    ALTER TABLE MOVIMIENTOS_PUNTOS ADD COMPROBANTES_id_comprobante INTEGER NULL;
GO

IF OBJECT_ID('MOVIMIENTOS_PUNTOS_COMPROBANTES_FK', 'F') IS NULL
    ALTER TABLE MOVIMIENTOS_PUNTOS ADD CONSTRAINT MOVIMIENTOS_PUNTOS_COMPROBANTES_FK
        FOREIGN KEY (COMPROBANTES_id_comprobante) REFERENCES COMPROBANTES (id_comprobante);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UQ_MOVIMIENTOS_COMPROBANTE')
    CREATE UNIQUE NONCLUSTERED INDEX UQ_MOVIMIENTOS_COMPROBANTE
        ON MOVIMIENTOS_PUNTOS (COMPROBANTES_id_comprobante)
        WHERE COMPROBANTES_id_comprobante IS NOT NULL;
GO
