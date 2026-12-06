-- =====================================================================
-- 003_datos_demo_fase3.sql
-- Datos de demostracion de la fase 3: empleados de Desarrollo de Negocios
-- (EMP004) y de TI (EMP005). Contrasena de desarrollo Demo2026!
-- =====================================================================
SET NOCOUNT ON;
GO

INSERT INTO USUARIOS (correo, password_hash, estado, ROLES_id_rol)
SELECT v.correo, '$2b$12$GnbW52jm.WaH.mj4mBrtBeJWk3rXZIQVm20QPrgi0.iafbbsiW2Cu', 'Activo', r.id_rol
FROM (VALUES ('empleado4@atlanticcity.pe'), ('empleado5@atlanticcity.pe')) AS v (correo)
CROSS JOIN ROLES r
WHERE r.nombre = 'Empleado';

INSERT INTO EMPLEADOS (codigo_empleado, nombres, apellidos, cargo, USUARIOS_id_usuario, GERENCIAS_id_gerencia)
SELECT v.codigo, v.nombres, v.apellidos, v.cargo, u.id_usuario, g.id_gerencia
FROM (VALUES
        ('EMP004', 'Lucia', 'Paredes', 'Analista de negocios', 'empleado4@atlanticcity.pe', 'Desarrollo de Negocios'),
        ('EMP005', 'Jorge', 'Salazar', 'Analista de sistemas', 'empleado5@atlanticcity.pe', 'TI')
     ) AS v (codigo, nombres, apellidos, cargo, correo, gerencia)
INNER JOIN USUARIOS u ON u.correo = v.correo
INNER JOIN GERENCIAS g ON g.nombre = v.gerencia;
GO
