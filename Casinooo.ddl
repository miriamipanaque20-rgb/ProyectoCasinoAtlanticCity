-- Generado por Oracle SQL Developer Data Modeler 24.3.1.351.0831
--   en:        2026-12-01 19:33:40 PET
--   sitio:      SQL Server 2012
--   tipo:      SQL Server 2012



CREATE TABLE ADJUNTOS_INCIDENCIA 
    (
     id_adjunto INTEGER NOT NULL , 
     nombre_archivo VARCHAR (255) NOT NULL , 
     tipo_archivo VARCHAR (10) NOT NULL , 
     ruta_url VARCHAR (500) NOT NULL , 
     fecha_carga DATETIME NOT NULL , 
     INCIDENCIAS_id_incidencia INTEGER NOT NULL 
    )
GO

ALTER TABLE ADJUNTOS_INCIDENCIA ADD CONSTRAINT ADJUNTOS_INCIDENCIA_PK PRIMARY KEY CLUSTERED (id_adjunto)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE CANJES_PROMOCIONES 
    (
     id_canje INTEGER NOT NULL , 
     fecha_canje DATETIME NOT NULL , 
     estado VARCHAR (20) NOT NULL , 
     CLIENTES_id_cliente INTEGER NOT NULL , 
     PROMOCIONES_id_promocion INTEGER NOT NULL 
    )
GO

ALTER TABLE CANJES_PROMOCIONES ADD CONSTRAINT CANJES_PROMOCIONES_PK PRIMARY KEY CLUSTERED (id_canje)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE CATEGORIAS_INCIDENCIAS 
    (
     id_categoria INTEGER NOT NULL , 
     nombre VARCHAR (60) NOT NULL 
    )
GO

ALTER TABLE CATEGORIAS_INCIDENCIAS ADD CONSTRAINT CATEGORIAS_INCIDENCIAS_PK PRIMARY KEY CLUSTERED (id_categoria)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE CLIENTE_SEGMENTO 
    (
     id_cliente_segmento INTEGER NOT NULL , 
     fecha_inicio DATE NOT NULL , 
     fecha_fin DATE , 
     CLIENTES_id_cliente INTEGER NOT NULL , 
     SEGMENTOS_id_segmento INTEGER NOT NULL 
    )
GO

ALTER TABLE CLIENTE_SEGMENTO ADD CONSTRAINT CLIENTE_SEGMENTO_PK PRIMARY KEY CLUSTERED (id_cliente_segmento)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE CLIENTES 
    (
     id_cliente INTEGER NOT NULL , 
     dni VARCHAR (15) NOT NULL , 
     nombres VARCHAR (80) NOT NULL , 
     apellidos VARCHAR (100) NOT NULL , 
     telefono VARCHAR (20) NOT NULL , 
     fecha_registro DATE NOT NULL , 
     USUARIOS_id_usuario INTEGER NOT NULL 
    )
GO 

    


CREATE UNIQUE NONCLUSTERED INDEX 
    CLIENTES__IDX ON CLIENTES 
    ( 
     USUARIOS_id_usuario 
    ) 
GO

ALTER TABLE CLIENTES ADD CONSTRAINT CLIENTES_PK PRIMARY KEY CLUSTERED (id_cliente)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE COMPROBANTES 
    (
     id_comprobante INTEGER NOT NULL , 
     tipo VARCHAR (20) NOT NULL , 
     numero VARCHAR (30) NOT NULL , 
     fecha_emision DATE NOT NULL , 
     total DECIMAL (12,2) NOT NULL , 
     CLIENTES_id_cliente INTEGER NOT NULL 
    )
GO

ALTER TABLE COMPROBANTES ADD CONSTRAINT COMPROBANTES_PK PRIMARY KEY CLUSTERED (id_comprobante)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE DETALLE_COMPROBANTE 
    (
     id_detalle INTEGER NOT NULL , 
     concepto VARCHAR (150) NOT NULL , 
     cantidad INTEGER NOT NULL , 
     precio_unitario DECIMAL (12,2) NOT NULL , 
     COMPROBANTES_id_comprobante INTEGER NOT NULL 
    )
GO

ALTER TABLE DETALLE_COMPROBANTE ADD CONSTRAINT DETALLE_COMPROBANTE_PK PRIMARY KEY CLUSTERED (id_detalle)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE EMPLEADOS 
    (
     id_empleado INTEGER NOT NULL , 
     codigo_empleado VARCHAR (20) NOT NULL , 
     nombres VARCHAR (80) NOT NULL , 
     apellidos VARCHAR (100) NOT NULL , 
     cargo VARCHAR (50) NOT NULL , 
     USUARIOS_id_usuario INTEGER NOT NULL , 
     GERENCIAS_id_gerencia INTEGER NOT NULL 
    )
GO 

    


CREATE UNIQUE NONCLUSTERED INDEX 
    EMPLEADOS__IDX ON EMPLEADOS 
    ( 
     USUARIOS_id_usuario 
    ) 
GO

ALTER TABLE EMPLEADOS ADD CONSTRAINT EMPLEADOS_PK PRIMARY KEY CLUSTERED (id_empleado)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE GERENCIAS 
    (
     id_gerencia INTEGER NOT NULL , 
     nombre VARCHAR (100) NOT NULL 
    )
GO

ALTER TABLE GERENCIAS ADD CONSTRAINT GERENCIAS_PK PRIMARY KEY CLUSTERED (id_gerencia)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE HISTORIAL_INCIDENCIAS 
    (
     id_historial INTEGER NOT NULL , 
     estado_anterior VARCHAR (20) , 
     estado_nuevo VARCHAR (20) NOT NULL , 
     comentario VARCHAR (500) , 
     fecha_cambio DATETIME NOT NULL , 
     INCIDENCIAS_id_incidencia INTEGER NOT NULL , 
     EMPLEADOS_id_empleado INTEGER 
    )
GO

ALTER TABLE HISTORIAL_INCIDENCIAS ADD CONSTRAINT HISTORIAL_INCIDENCIAS_PK PRIMARY KEY CLUSTERED (id_historial)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE INCIDENCIAS 
    (
     id_incidencia INTEGER NOT NULL , 
     asunto VARCHAR (150) NOT NULL , 
     descripcion VARCHAR (500) NOT NULL , 
     estado VARCHAR (20) NOT NULL , 
     fecha_registro DATETIME NOT NULL , 
     CATEGORIAS_INCIDENCIAS_id_categoria INTEGER NOT NULL , 
     CLIENTES_id_cliente INTEGER NOT NULL , 
     EMPLEADOS_id_empleado INTEGER , 
     numero_caso VARCHAR (20) NOT NULL , 
     tipo VARCHAR (20) NOT NULL , 
     respuesta_solucion VARCHAR (500) , 
     fecha_cierre DATETIME 
    )
GO

ALTER TABLE INCIDENCIAS ADD CONSTRAINT INCIDENCIAS_PK PRIMARY KEY CLUSTERED (id_incidencia)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE JUEGOS 
    (
     id_juego INTEGER NOT NULL , 
     nombre VARCHAR (100) NOT NULL , 
     descripcion VARCHAR (300) 
    )
GO

ALTER TABLE JUEGOS ADD CONSTRAINT JUEGOS_PK PRIMARY KEY CLUSTERED (id_juego)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE MOVIMIENTOS_PUNTOS 
    (
     id_movimiento INTEGER NOT NULL , 
     tipo_movimiento VARCHAR (30) NOT NULL , 
     puntos INTEGER NOT NULL , 
     fecha DATETIME NOT NULL , 
     CLIENTES_id_cliente INTEGER NOT NULL , 
     VISITAS_id_visita INTEGER , 
     concepto VARCHAR (150) NOT NULL 
    )
GO

ALTER TABLE MOVIMIENTOS_PUNTOS ADD CONSTRAINT MOVIMIENTOS_PUNTOS_PK PRIMARY KEY CLUSTERED (id_movimiento)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE NOTIFICACIONES 
    (
     id_notificacion INTEGER NOT NULL , 
     mensaje VARCHAR (500) NOT NULL , 
     fecha DATETIME NOT NULL , 
     estado VARCHAR (20) NOT NULL , 
     USUARIOS_id_usuario INTEGER NOT NULL 
    )
GO

ALTER TABLE NOTIFICACIONES ADD CONSTRAINT NOTIFICACIONES_PK PRIMARY KEY CLUSTERED (id_notificacion)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE PROMOCION_SEGMENTO 
    (
     id_promocion_segmento INTEGER NOT NULL , 
     PROMOCIONES_id_promocion INTEGER NOT NULL , 
     SEGMENTOS_id_segmento INTEGER NOT NULL 
    )
GO

ALTER TABLE PROMOCION_SEGMENTO ADD CONSTRAINT PROMOCION_SEGMENTO_PK PRIMARY KEY CLUSTERED (id_promocion_segmento)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE PROMOCIONES 
    (
     id_promocion INTEGER NOT NULL , 
     codigo VARCHAR (20) NOT NULL , 
     nombre VARCHAR (100) NOT NULL , 
     descuento DECIMAL (5,2) NOT NULL , 
     fecha_inicio DATE NOT NULL , 
     fecha_fin DATE NOT NULL , 
     estado VARCHAR (20) NOT NULL , 
     descripcion VARCHAR (300) , 
     puntos_requeridos INTEGER NOT NULL , 
     cupos INTEGER NOT NULL 
    )
GO

ALTER TABLE PROMOCIONES ADD CONSTRAINT PROMOCIONES_PK PRIMARY KEY CLUSTERED (id_promocion)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE ROLES 
    (
     id_rol INTEGER NOT NULL , 
     nombre VARCHAR (50) NOT NULL , 
     descripcion VARCHAR (150) NOT NULL 
    )
GO

ALTER TABLE ROLES ADD CONSTRAINT ROLES_PK PRIMARY KEY CLUSTERED (id_rol)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE SEGMENTOS 
    (
     id_segmento INTEGER NOT NULL , 
     nombre VARCHAR (50) NOT NULL , 
     descripcion VARCHAR (150) NOT NULL 
    )
GO

ALTER TABLE SEGMENTOS ADD CONSTRAINT SEGMENTOS_PK PRIMARY KEY CLUSTERED (id_segmento)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE USUARIOS 
    (
     id_usuario INTEGER NOT NULL , 
     correo VARCHAR (100) NOT NULL , 
     password_hash VARCHAR (255) NOT NULL , 
     estado VARCHAR (20) NOT NULL , 
     ROLES_id_rol INTEGER NOT NULL 
    )
GO

ALTER TABLE USUARIOS ADD CONSTRAINT USUARIOS_PK PRIMARY KEY CLUSTERED (id_usuario)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

CREATE TABLE VISITAS 
    (
     id_visita INTEGER NOT NULL , 
     fecha_visita DATETIME NOT NULL , 
     estado VARCHAR (20) NOT NULL , 
     CLIENTES_id_cliente INTEGER NOT NULL , 
     EMPLEADOS_id_empleado INTEGER , 
     JUEGOS_id_juego INTEGER 
    )
GO

ALTER TABLE VISITAS ADD CONSTRAINT VISITAS_PK PRIMARY KEY CLUSTERED (id_visita)
     WITH (
     ALLOW_PAGE_LOCKS = ON , 
     ALLOW_ROW_LOCKS = ON )
GO

ALTER TABLE ADJUNTOS_INCIDENCIA 
    ADD CONSTRAINT ADJUNTOS_INCIDENCIA_INCIDENCIAS_FK FOREIGN KEY 
    ( 
     INCIDENCIAS_id_incidencia
    ) 
    REFERENCES INCIDENCIAS 
    ( 
     id_incidencia 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE CANJES_PROMOCIONES 
    ADD CONSTRAINT CANJES_PROMOCIONES_CLIENTES_FK FOREIGN KEY 
    ( 
     CLIENTES_id_cliente
    ) 
    REFERENCES CLIENTES 
    ( 
     id_cliente 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE CANJES_PROMOCIONES 
    ADD CONSTRAINT CANJES_PROMOCIONES_PROMOCIONES_FK FOREIGN KEY 
    ( 
     PROMOCIONES_id_promocion
    ) 
    REFERENCES PROMOCIONES 
    ( 
     id_promocion 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE CLIENTE_SEGMENTO 
    ADD CONSTRAINT CLIENTE_SEGMENTO_CLIENTES_FK FOREIGN KEY 
    ( 
     CLIENTES_id_cliente
    ) 
    REFERENCES CLIENTES 
    ( 
     id_cliente 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE CLIENTE_SEGMENTO 
    ADD CONSTRAINT CLIENTE_SEGMENTO_SEGMENTOS_FK FOREIGN KEY 
    ( 
     SEGMENTOS_id_segmento
    ) 
    REFERENCES SEGMENTOS 
    ( 
     id_segmento 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE CLIENTES 
    ADD CONSTRAINT CLIENTES_USUARIOS_FK FOREIGN KEY 
    ( 
     USUARIOS_id_usuario
    ) 
    REFERENCES USUARIOS 
    ( 
     id_usuario 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE COMPROBANTES 
    ADD CONSTRAINT COMPROBANTES_CLIENTES_FK FOREIGN KEY 
    ( 
     CLIENTES_id_cliente
    ) 
    REFERENCES CLIENTES 
    ( 
     id_cliente 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE DETALLE_COMPROBANTE 
    ADD CONSTRAINT DETALLE_COMPROBANTE_COMPROBANTES_FK FOREIGN KEY 
    ( 
     COMPROBANTES_id_comprobante
    ) 
    REFERENCES COMPROBANTES 
    ( 
     id_comprobante 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE EMPLEADOS 
    ADD CONSTRAINT EMPLEADOS_GERENCIAS_FK FOREIGN KEY 
    ( 
     GERENCIAS_id_gerencia
    ) 
    REFERENCES GERENCIAS 
    ( 
     id_gerencia 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE EMPLEADOS 
    ADD CONSTRAINT EMPLEADOS_USUARIOS_FK FOREIGN KEY 
    ( 
     USUARIOS_id_usuario
    ) 
    REFERENCES USUARIOS 
    ( 
     id_usuario 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE HISTORIAL_INCIDENCIAS 
    ADD CONSTRAINT HISTORIAL_INCIDENCIAS_EMPLEADOS_FK FOREIGN KEY 
    ( 
     EMPLEADOS_id_empleado
    ) 
    REFERENCES EMPLEADOS 
    ( 
     id_empleado 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE HISTORIAL_INCIDENCIAS 
    ADD CONSTRAINT HISTORIAL_INCIDENCIAS_INCIDENCIAS_FK FOREIGN KEY 
    ( 
     INCIDENCIAS_id_incidencia
    ) 
    REFERENCES INCIDENCIAS 
    ( 
     id_incidencia 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE INCIDENCIAS 
    ADD CONSTRAINT INCIDENCIAS_CATEGORIAS_INCIDENCIAS_FK FOREIGN KEY 
    ( 
     CATEGORIAS_INCIDENCIAS_id_categoria
    ) 
    REFERENCES CATEGORIAS_INCIDENCIAS 
    ( 
     id_categoria 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE INCIDENCIAS 
    ADD CONSTRAINT INCIDENCIAS_CLIENTES_FK FOREIGN KEY 
    ( 
     CLIENTES_id_cliente
    ) 
    REFERENCES CLIENTES 
    ( 
     id_cliente 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE INCIDENCIAS 
    ADD CONSTRAINT INCIDENCIAS_EMPLEADOS_FK FOREIGN KEY 
    ( 
     EMPLEADOS_id_empleado
    ) 
    REFERENCES EMPLEADOS 
    ( 
     id_empleado 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE MOVIMIENTOS_PUNTOS 
    ADD CONSTRAINT MOVIMIENTOS_PUNTOS_CLIENTES_FK FOREIGN KEY 
    ( 
     CLIENTES_id_cliente
    ) 
    REFERENCES CLIENTES 
    ( 
     id_cliente 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE MOVIMIENTOS_PUNTOS 
    ADD CONSTRAINT MOVIMIENTOS_PUNTOS_VISITAS_FK FOREIGN KEY 
    ( 
     VISITAS_id_visita
    ) 
    REFERENCES VISITAS 
    ( 
     id_visita 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE NOTIFICACIONES 
    ADD CONSTRAINT NOTIFICACIONES_USUARIOS_FK FOREIGN KEY 
    ( 
     USUARIOS_id_usuario
    ) 
    REFERENCES USUARIOS 
    ( 
     id_usuario 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE PROMOCION_SEGMENTO 
    ADD CONSTRAINT PROMOCION_SEGMENTO_PROMOCIONES_FK FOREIGN KEY 
    ( 
     PROMOCIONES_id_promocion
    ) 
    REFERENCES PROMOCIONES 
    ( 
     id_promocion 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE PROMOCION_SEGMENTO 
    ADD CONSTRAINT PROMOCION_SEGMENTO_SEGMENTOS_FK FOREIGN KEY 
    ( 
     SEGMENTOS_id_segmento
    ) 
    REFERENCES SEGMENTOS 
    ( 
     id_segmento 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE USUARIOS 
    ADD CONSTRAINT USUARIOS_ROLES_FK FOREIGN KEY 
    ( 
     ROLES_id_rol
    ) 
    REFERENCES ROLES 
    ( 
     id_rol 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE VISITAS 
    ADD CONSTRAINT VISITAS_CLIENTES_FK FOREIGN KEY 
    ( 
     CLIENTES_id_cliente
    ) 
    REFERENCES CLIENTES 
    ( 
     id_cliente 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE VISITAS 
    ADD CONSTRAINT VISITAS_EMPLEADOS_FK FOREIGN KEY 
    ( 
     EMPLEADOS_id_empleado
    ) 
    REFERENCES EMPLEADOS 
    ( 
     id_empleado 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO

ALTER TABLE VISITAS 
    ADD CONSTRAINT VISITAS_JUEGOS_FK FOREIGN KEY 
    ( 
     JUEGOS_id_juego
    ) 
    REFERENCES JUEGOS 
    ( 
     id_juego 
    ) 
    ON DELETE NO ACTION 
    ON UPDATE NO ACTION 
GO



-- Informe de Resumen de Oracle SQL Developer Data Modeler: 
-- 
-- CREATE TABLE                            20
-- CREATE INDEX                             2
-- ALTER TABLE                             44
-- CREATE VIEW                              0
-- ALTER VIEW                               0
-- CREATE PACKAGE                           0
-- CREATE PACKAGE BODY                      0
-- CREATE PROCEDURE                         0
-- CREATE FUNCTION                          0
-- CREATE TRIGGER                           0
-- ALTER TRIGGER                            0
-- CREATE DATABASE                          0
-- CREATE DEFAULT                           0
-- CREATE INDEX ON VIEW                     0
-- CREATE ROLLBACK SEGMENT                  0
-- CREATE ROLE                              0
-- CREATE RULE                              0
-- CREATE SCHEMA                            0
-- CREATE SEQUENCE                          0
-- CREATE PARTITION FUNCTION                0
-- CREATE PARTITION SCHEME                  0
-- 
-- DROP DATABASE                            0
-- 
-- ERRORS                                   0
-- WARNINGS                                 0
