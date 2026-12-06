-- =====================================================================
-- 006_correcciones_promociones.sql
-- Correcciones y promociones (cambio OpenSpec `correcciones-y-promociones`,
-- huecos H3, H4, H5 y H7): anulacion de comprobantes y ajustes de puntos,
-- suspension de promociones, alcance y tope del beneficio y promociones
-- dirigidas a un juego.
-- Idempotente: se puede ejecutar mas de una vez.
-- =====================================================================
SET NOCOUNT ON;
GO

-- ---------------------------------------------------------------------
-- 1. Comprobantes: estado y datos de la anulacion
-- ---------------------------------------------------------------------
IF COL_LENGTH('dbo.COMPROBANTES', 'estado') IS NULL
    ALTER TABLE COMPROBANTES ADD
        estado               VARCHAR(20)   NOT NULL CONSTRAINT DF_COMPROBANTES_ESTADO DEFAULT 'Vigente',
        motivo_anulacion     NVARCHAR(300) NULL,
        fecha_anulacion      DATETIME      NULL,
        USUARIOS_id_anulador INTEGER       NULL;
GO

IF OBJECT_ID('CK_COMPROBANTES_ESTADO', 'C') IS NULL
    ALTER TABLE COMPROBANTES ADD CONSTRAINT CK_COMPROBANTES_ESTADO
        CHECK (estado IN ('Vigente', 'Anulado')
               AND (estado = 'Vigente' OR (motivo_anulacion IS NOT NULL AND fecha_anulacion IS NOT NULL)));
GO

IF OBJECT_ID('COMPROBANTES_ANULADOR_FK', 'F') IS NULL
    ALTER TABLE COMPROBANTES ADD CONSTRAINT COMPROBANTES_ANULADOR_FK
        FOREIGN KEY (USUARIOS_id_anulador) REFERENCES USUARIOS (id_usuario);
GO

-- ---------------------------------------------------------------------
-- 2. Movimientos de puntos: tipo Ajuste (anulaciones y ajustes manuales).
--    Sigue habiendo un solo abono por comprobante; la reversion de una
--    anulacion queda vinculada al mismo comprobante.
-- ---------------------------------------------------------------------
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_MOVIMIENTOS_TIPO'
           AND definition NOT LIKE '%Ajuste%')
    ALTER TABLE MOVIMIENTOS_PUNTOS DROP CONSTRAINT CK_MOVIMIENTOS_TIPO;
GO

IF OBJECT_ID('CK_MOVIMIENTOS_TIPO', 'C') IS NULL
    ALTER TABLE MOVIMIENTOS_PUNTOS ADD CONSTRAINT CK_MOVIMIENTOS_TIPO
        CHECK (tipo_movimiento IN ('Acumulacion', 'Canje', 'Ajuste'));
GO

IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UQ_MOVIMIENTOS_COMPROBANTE'
           AND filter_definition NOT LIKE '%Acumulacion%')
    DROP INDEX UQ_MOVIMIENTOS_COMPROBANTE ON MOVIMIENTOS_PUNTOS;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UQ_MOVIMIENTOS_COMPROBANTE')
    CREATE UNIQUE NONCLUSTERED INDEX UQ_MOVIMIENTOS_COMPROBANTE
        ON MOVIMIENTOS_PUNTOS (COMPROBANTES_id_comprobante, tipo_movimiento)
        WHERE COMPROBANTES_id_comprobante IS NOT NULL AND tipo_movimiento = 'Acumulacion';
GO

-- ---------------------------------------------------------------------
-- 3. Promociones: estado Suspendida, alcance, tope y juego
-- ---------------------------------------------------------------------
IF COL_LENGTH('dbo.PROMOCIONES', 'aplica_a') IS NULL
    ALTER TABLE PROMOCIONES ADD
        aplica_a                VARCHAR(30)   NOT NULL CONSTRAINT DF_PROMOCIONES_APLICA_A DEFAULT 'Todos',
        tope_descuento          DECIMAL(10,2) NULL,
        JUEGOS_id_juego         INTEGER       NULL,
        motivo_suspension       NVARCHAR(300) NULL,
        fecha_suspension        DATETIME      NULL,
        USUARIOS_id_suspension  INTEGER       NULL;
GO

IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_PROMOCIONES_ESTADO'
           AND definition NOT LIKE '%Suspendida%')
    ALTER TABLE PROMOCIONES DROP CONSTRAINT CK_PROMOCIONES_ESTADO;
GO

IF OBJECT_ID('CK_PROMOCIONES_ESTADO', 'C') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT CK_PROMOCIONES_ESTADO
        CHECK (estado IN ('Borrador', 'Aprobada', 'Activa', 'Finalizada', 'Agotada', 'Suspendida'));
GO

IF OBJECT_ID('CK_PROMOCIONES_APLICA_A', 'C') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT CK_PROMOCIONES_APLICA_A
        CHECK (aplica_a IN ('Todos', 'Bar', 'Restaurante', 'Juego', 'Entradas y eventos', 'Estacionamiento'));
GO

IF OBJECT_ID('CK_PROMOCIONES_TOPE', 'C') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT CK_PROMOCIONES_TOPE
        CHECK (tope_descuento IS NULL OR (tope_descuento > 0 AND tope_descuento <= 100000));
GO

IF OBJECT_ID('CK_PROMOCIONES_SUSPENSION', 'C') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT CK_PROMOCIONES_SUSPENSION
        CHECK (estado <> 'Suspendida' OR (motivo_suspension IS NOT NULL AND fecha_suspension IS NOT NULL));
GO

IF OBJECT_ID('PROMOCIONES_JUEGOS_FK', 'F') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT PROMOCIONES_JUEGOS_FK
        FOREIGN KEY (JUEGOS_id_juego) REFERENCES JUEGOS (id_juego);
GO

IF OBJECT_ID('PROMOCIONES_SUSPENSION_FK', 'F') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT PROMOCIONES_SUSPENSION_FK
        FOREIGN KEY (USUARIOS_id_suspension) REFERENCES USUARIOS (id_usuario);
GO
