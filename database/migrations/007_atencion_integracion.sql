-- =====================================================================
-- 007_atencion_integracion.sql
-- Atencion e integracion (cambio OpenSpec `atencion-e-integracion`, huecos
-- H8 y H9): comentarios del cliente y de los empleados en el historial de los
-- casos y avisos al cliente vinculados a su caso.
-- Idempotente: se puede ejecutar mas de una vez.
-- =====================================================================
SET NOCOUNT ON;
GO

-- Historial de casos: tipo de registro y autor cliente (los comentarios y la reapertura del cliente)
IF COL_LENGTH('dbo.HISTORIAL_INCIDENCIAS', 'tipo') IS NULL
    ALTER TABLE HISTORIAL_INCIDENCIAS ADD
        tipo                VARCHAR(20) NOT NULL CONSTRAINT DF_HISTORIAL_TIPO DEFAULT 'Estado',
        CLIENTES_id_cliente INTEGER     NULL;
GO

IF OBJECT_ID('CK_HISTORIAL_TIPO', 'C') IS NULL
    ALTER TABLE HISTORIAL_INCIDENCIAS ADD CONSTRAINT CK_HISTORIAL_TIPO
        CHECK (tipo IN ('Estado', 'Comentario') AND (tipo = 'Estado' OR comentario IS NOT NULL));
GO

IF OBJECT_ID('HISTORIAL_INCIDENCIAS_CLIENTES_FK', 'F') IS NULL
    ALTER TABLE HISTORIAL_INCIDENCIAS ADD CONSTRAINT HISTORIAL_INCIDENCIAS_CLIENTES_FK
        FOREIGN KEY (CLIENTES_id_cliente) REFERENCES CLIENTES (id_cliente);
GO

-- Avisos vinculados a un caso
IF COL_LENGTH('dbo.NOTIFICACIONES', 'INCIDENCIAS_id_incidencia') IS NULL
    ALTER TABLE NOTIFICACIONES ADD INCIDENCIAS_id_incidencia INTEGER NULL;
GO

IF OBJECT_ID('NOTIFICACIONES_INCIDENCIAS_FK', 'F') IS NULL
    ALTER TABLE NOTIFICACIONES ADD CONSTRAINT NOTIFICACIONES_INCIDENCIAS_FK
        FOREIGN KEY (INCIDENCIAS_id_incidencia) REFERENCES INCIDENCIAS (id_incidencia);
GO
