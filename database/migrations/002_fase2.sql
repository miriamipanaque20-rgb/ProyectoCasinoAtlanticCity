-- =====================================================================
-- 002_fase2.sql
-- Cambios de esquema de la fase 2 (segmentacion, promociones, canjes y avisos).
-- Idempotente: se puede ejecutar mas de una vez.
-- =====================================================================
SET NOCOUNT ON;
GO

-- ---------------------------------------------------------------------
-- 0. Verificacion previa: datos que impedirian aplicar los CHECK y los
--    indices unicos de esta migracion. Si hay alguno, se detiene.
-- ---------------------------------------------------------------------
IF EXISTS (SELECT 1 FROM PROMOCIONES WHERE estado NOT IN ('Borrador', 'Aprobada', 'Activa', 'Finalizada', 'Agotada'))
   OR EXISTS (SELECT 1 FROM PROMOCIONES WHERE fecha_fin < fecha_inicio OR descuento NOT BETWEEN 0 AND 100
                                         OR cupos < 1 OR puntos_requeridos < 0)
   OR EXISTS (SELECT 1 FROM CANJES_PROMOCIONES WHERE estado <> 'Completado')
   OR EXISTS (SELECT 1 FROM CANJES_PROMOCIONES GROUP BY CLIENTES_id_cliente, PROMOCIONES_id_promocion HAVING COUNT(*) > 1)
   OR EXISTS (SELECT 1 FROM NOTIFICACIONES WHERE estado NOT IN ('Enviada', 'Pendiente', 'No leida', 'Leida'))
BEGIN
    THROW 50002, 'La base tiene datos fuera de las reglas de la fase 2 (estados de promociones, canjes o avisos). Corrijalos antes de aplicar 002_fase2.sql.', 1;
END
GO

-- ---------------------------------------------------------------------
-- 1. Avisos: estados de lectura y promocion de origen
--    Enviada -> Leida, Pendiente -> No leida (datos del modelo original)
-- ---------------------------------------------------------------------
UPDATE NOTIFICACIONES SET estado = 'Leida' WHERE estado = 'Enviada';
UPDATE NOTIFICACIONES SET estado = 'No leida' WHERE estado = 'Pendiente';
GO

IF COL_LENGTH('dbo.NOTIFICACIONES', 'PROMOCIONES_id_promocion') IS NULL
    ALTER TABLE NOTIFICACIONES ADD PROMOCIONES_id_promocion INTEGER NULL;
GO

IF OBJECT_ID('NOTIFICACIONES_PROMOCIONES_FK', 'F') IS NULL
    ALTER TABLE NOTIFICACIONES ADD CONSTRAINT NOTIFICACIONES_PROMOCIONES_FK
        FOREIGN KEY (PROMOCIONES_id_promocion) REFERENCES PROMOCIONES (id_promocion);
GO

IF OBJECT_ID('CK_NOTIFICACIONES_ESTADO', 'C') IS NULL
    ALTER TABLE NOTIFICACIONES ADD CONSTRAINT CK_NOTIFICACIONES_ESTADO
        CHECK (estado IN ('No leida', 'Leida'));
GO

-- Un aviso por cliente y promocion, aunque la activacion se ejecute dos veces
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UQ_NOTIFICACIONES_USUARIO_PROMOCION')
    CREATE UNIQUE NONCLUSTERED INDEX UQ_NOTIFICACIONES_USUARIO_PROMOCION
        ON NOTIFICACIONES (USUARIOS_id_usuario, PROMOCIONES_id_promocion)
        WHERE PROMOCIONES_id_promocion IS NOT NULL;
GO

-- ---------------------------------------------------------------------
-- 2. Promociones: autoria, aprobacion y reglas de datos
-- ---------------------------------------------------------------------
IF COL_LENGTH('dbo.PROMOCIONES', 'EMPLEADOS_id_autor') IS NULL
    ALTER TABLE PROMOCIONES ADD
        EMPLEADOS_id_autor     INTEGER NULL,
        USUARIOS_id_aprobador  INTEGER NULL,
        fecha_aprobacion       DATETIME NULL,
        observacion_revision   VARCHAR(500) NULL;
GO

IF OBJECT_ID('PROMOCIONES_AUTOR_FK', 'F') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT PROMOCIONES_AUTOR_FK
        FOREIGN KEY (EMPLEADOS_id_autor) REFERENCES EMPLEADOS (id_empleado);
GO

IF OBJECT_ID('PROMOCIONES_APROBADOR_FK', 'F') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT PROMOCIONES_APROBADOR_FK
        FOREIGN KEY (USUARIOS_id_aprobador) REFERENCES USUARIOS (id_usuario);
GO

IF OBJECT_ID('CK_PROMOCIONES_ESTADO', 'C') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT CK_PROMOCIONES_ESTADO
        CHECK (estado IN ('Borrador', 'Aprobada', 'Activa', 'Finalizada', 'Agotada'));
GO

IF OBJECT_ID('CK_PROMOCIONES_DATOS', 'C') IS NULL
    ALTER TABLE PROMOCIONES ADD CONSTRAINT CK_PROMOCIONES_DATOS
        CHECK (fecha_fin >= fecha_inicio AND descuento BETWEEN 0 AND 100 AND cupos >= 1 AND puntos_requeridos >= 0);
GO

-- ---------------------------------------------------------------------
-- 3. Canjes: estado y un canje por cliente y promocion
-- ---------------------------------------------------------------------
IF OBJECT_ID('CK_CANJES_ESTADO', 'C') IS NULL
    ALTER TABLE CANJES_PROMOCIONES ADD CONSTRAINT CK_CANJES_ESTADO
        CHECK (estado IN ('Completado'));
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UQ_CANJES_CLIENTE_PROMOCION')
    CREATE UNIQUE NONCLUSTERED INDEX UQ_CANJES_CLIENTE_PROMOCION
        ON CANJES_PROMOCIONES (CLIENTES_id_cliente, PROMOCIONES_id_promocion)
        WHERE estado = 'Completado';
GO

-- ---------------------------------------------------------------------
-- 4. Registro de ejecuciones de la segmentacion (Anexo 6.1)
-- ---------------------------------------------------------------------
IF OBJECT_ID('dbo.SEGMENTACION_EJECUCIONES', 'U') IS NULL
BEGIN
    CREATE TABLE SEGMENTACION_EJECUCIONES
    (
        id_ejecucion        INTEGER IDENTITY(1,1) NOT NULL,
        fecha               DATETIME NOT NULL,
        origen              VARCHAR(20) NOT NULL,
        USUARIOS_id_usuario INTEGER NULL,
        clientes_evaluados  INTEGER NOT NULL,
        cambios             INTEGER NOT NULL,
        CONSTRAINT SEGMENTACION_EJECUCIONES_PK PRIMARY KEY (id_ejecucion),
        CONSTRAINT SEGMENTACION_EJECUCIONES_USUARIOS_FK FOREIGN KEY (USUARIOS_id_usuario) REFERENCES USUARIOS (id_usuario),
        CONSTRAINT CK_SEGMENTACION_ORIGEN CHECK (origen IN ('Automatico', 'Manual'))
    );
END
GO
