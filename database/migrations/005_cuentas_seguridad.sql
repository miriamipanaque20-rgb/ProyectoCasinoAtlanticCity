-- =====================================================================
-- 005_cuentas_seguridad.sql
-- Cuentas y seguridad (cambio OpenSpec `cuentas-y-seguridad`, huecos H1, H2,
-- H13, H14 y H19): intentos fallidos y cambio obligatorio de contrasena,
-- consentimiento del cliente, bitacora de auditoria, codigo de empleado unico
-- y categoria de casos sobre datos personales.
-- Idempotente: se puede ejecutar mas de una vez.
-- =====================================================================
SET NOCOUNT ON;
GO

IF EXISTS (SELECT 1 FROM EMPLEADOS GROUP BY codigo_empleado HAVING COUNT(*) > 1)
    THROW 50005, 'Hay codigos de empleado repetidos. Corrijalos antes de aplicar 005_cuentas_seguridad.sql.', 1;
GO

-- Usuarios: intentos fallidos, bloqueo temporal y cambio obligatorio de contrasena
IF COL_LENGTH('dbo.USUARIOS', 'intentos_fallidos') IS NULL
    ALTER TABLE USUARIOS ADD
        intentos_fallidos     INT      NOT NULL CONSTRAINT DF_USUARIOS_INTENTOS DEFAULT 0,
        bloqueado_hasta       DATETIME NULL,
        debe_cambiar_password BIT      NOT NULL CONSTRAINT DF_USUARIOS_DEBE_CAMBIAR DEFAULT 0;
GO

-- Clientes: consentimiento para el tratamiento de datos personales (Ley 29733).
-- Los clientes ya registrados por Servicio al Cliente se consideran con consentimiento
-- desde su fecha de registro; los importados por archivo lo aceptan al ingresar.
IF COL_LENGTH('dbo.CLIENTES', 'fecha_consentimiento') IS NULL
BEGIN
    ALTER TABLE CLIENTES ADD fecha_consentimiento DATETIME NULL;
    EXEC sp_executesql N'
        UPDATE c SET fecha_consentimiento = CAST(c.fecha_registro AS DATETIME)
        FROM CLIENTES c INNER JOIN USUARIOS u ON u.id_usuario = c.USUARIOS_id_usuario
        WHERE u.estado = ''Activo'';';
END
GO

-- Bitacora de acciones sensibles
IF OBJECT_ID('dbo.AUDITORIA', 'U') IS NULL
    CREATE TABLE AUDITORIA
    (
        id_auditoria        INT IDENTITY(1,1) NOT NULL,
        fecha               DATETIME      NOT NULL CONSTRAINT DF_AUDITORIA_FECHA DEFAULT GETDATE(),
        USUARIOS_id_usuario INT           NULL,
        actor               NVARCHAR(150) NOT NULL,
        accion              NVARCHAR(60)  NOT NULL,
        entidad             NVARCHAR(40)  NULL,
        id_entidad          NVARCHAR(40)  NULL,
        detalle             NVARCHAR(400) NULL,
        CONSTRAINT AUDITORIA_PK PRIMARY KEY (id_auditoria),
        CONSTRAINT AUDITORIA_USUARIOS_FK FOREIGN KEY (USUARIOS_id_usuario) REFERENCES USUARIOS (id_usuario)
    );
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_AUDITORIA_FECHA')
    CREATE NONCLUSTERED INDEX IX_AUDITORIA_FECHA ON AUDITORIA (fecha DESC);
GO

-- Codigo de empleado unico
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UQ_EMPLEADOS_CODIGO')
    CREATE UNIQUE NONCLUSTERED INDEX UQ_EMPLEADOS_CODIGO ON EMPLEADOS (codigo_empleado);
GO

-- Categoria para solicitudes de acceso, correccion o eliminacion de datos personales
IF NOT EXISTS (SELECT 1 FROM CATEGORIAS_INCIDENCIAS WHERE nombre = 'Datos personales')
    INSERT INTO CATEGORIAS_INCIDENCIAS (nombre) VALUES ('Datos personales');
GO
