-- =====================================================================
-- 004_codigo_canje.sql
-- Codigo unico de canje: el cliente lo conserva hasta usarlo y la caja lo
-- valida para aplicar el descuento (cambio OpenSpec `codigo-canje`).
-- Idempotente: se puede ejecutar mas de una vez.
-- Los canjes anteriores quedan sin codigo y se consideran usados.
-- =====================================================================
SET NOCOUNT ON;
GO

IF COL_LENGTH('dbo.CANJES_PROMOCIONES', 'codigo') IS NULL
    ALTER TABLE CANJES_PROMOCIONES ADD
        codigo          VARCHAR(12)   NULL,
        fecha_uso       DATETIME      NULL,
        referencia_uso  NVARCHAR(100) NULL;
GO

-- Un codigo no se repite entre canjes
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UQ_CANJES_CODIGO')
    CREATE UNIQUE NONCLUSTERED INDEX UQ_CANJES_CODIGO ON CANJES_PROMOCIONES (codigo) WHERE codigo IS NOT NULL;
GO

-- Formato AC-XXXX-XXXX
IF OBJECT_ID('CK_CANJES_CODIGO', 'C') IS NULL
    ALTER TABLE CANJES_PROMOCIONES ADD CONSTRAINT CK_CANJES_CODIGO
        CHECK (codigo IS NULL OR codigo LIKE 'AC-[2-9A-Z][2-9A-Z][2-9A-Z][2-9A-Z]-[2-9A-Z][2-9A-Z][2-9A-Z][2-9A-Z]');
GO
