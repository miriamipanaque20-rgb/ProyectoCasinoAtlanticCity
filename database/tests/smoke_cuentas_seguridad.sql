-- =====================================================================
-- smoke_cuentas_seguridad.sql
-- Pruebas de humo de cuentas y seguridad (cambio OpenSpec `cuentas-y-seguridad`).
-- Corre dentro de una transaccion que se deshace al final.
-- Ejecutar: .\database\desplegar_local.ps1 -Recrear -Pruebas
-- =====================================================================
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @r TABLE (n INT IDENTITY, prueba NVARCHAR(300), ok BIT);
DECLARE @err INT, @txt NVARCHAR(400), @msg NVARCHAR(400), @i INT;

BEGIN TRAN;

DECLARE @u_carlos INT = (SELECT USUARIOS_id_usuario FROM CLIENTES WHERE dni = '74125896');
DECLARE @admin INT = (SELECT TOP 1 u.id_usuario FROM USUARIOS u INNER JOIN ROLES r ON r.id_rol = u.ROLES_id_rol WHERE r.nombre = 'Administrador');
DECLARE @g_mk INT = (SELECT id_gerencia FROM GERENCIAS WHERE nombre = 'Marketing');

-- ---------------------------------------------------------------- 1.1 migracion
INSERT @r SELECT N'1.1 los clientes demo activos tienen consentimiento desde su registro',
    CASE WHEN NOT EXISTS (SELECT 1 FROM CLIENTES c INNER JOIN USUARIOS u ON u.id_usuario = c.USUARIOS_id_usuario
                          WHERE u.estado = 'Activo' AND c.fecha_consentimiento IS NULL) THEN 1 ELSE 0 END;
INSERT @r SELECT N'1.1 existe la categoria Datos personales',
    CASE WHEN EXISTS (SELECT 1 FROM CATEGORIAS_INCIDENCIAS WHERE nombre = 'Datos personales') THEN 1 ELSE 0 END;
SET @err = 0;
BEGIN TRY UPDATE EMPLEADOS SET codigo_empleado = 'EMP001' WHERE codigo_empleado = 'EMP002'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.1 el codigo de empleado no se repite', CASE WHEN @err IN (2601, 2627) THEN 1 ELSE 0 END);

-- ---------------------------------------------------------------- intentos fallidos
CREATE TABLE #int (bloqueada BIT, bloqueado_hasta DATETIME);
SET @i = 1;
WHILE @i <= 4
BEGIN
    DELETE #int; INSERT #int EXEC dbo.usp_Auth_RegistrarIntento @u_carlos, 0; SET @i += 1;
END
INSERT @r SELECT N'1.2 cuatro intentos fallidos no bloquean',
    CASE WHEN bloqueada = 0 AND bloqueado_hasta IS NULL
          AND (SELECT intentos_fallidos FROM USUARIOS WHERE id_usuario = @u_carlos) = 4 THEN 1 ELSE 0 END FROM #int;
DELETE #int; INSERT #int EXEC dbo.usp_Auth_RegistrarIntento @u_carlos, 0;
INSERT @r SELECT N'1.2 el quinto intento fallido bloquea 15 minutos y reinicia la cuenta',
    CASE WHEN bloqueada = 1 AND DATEDIFF(MINUTE, GETDATE(), bloqueado_hasta) BETWEEN 14 AND 15
          AND (SELECT intentos_fallidos FROM USUARIOS WHERE id_usuario = @u_carlos) = 0 THEN 1 ELSE 0 END FROM #int;
CREATE TABLE #auth (id_usuario INT, correo VARCHAR(100), password_hash VARCHAR(255), estado VARCHAR(20),
                    bloqueado_hasta DATETIME, bloqueado BIT, debe_cambiar_password BIT, rol VARCHAR(50), id_cliente INT,
                    nombres VARCHAR(80), apellidos VARCHAR(100), fecha_consentimiento DATETIME);
INSERT #auth EXEC dbo.usp_Auth_ObtenerUsuarioPorCorreo N'cliente1@atlanticcity.pe';
INSERT @r SELECT N'1.2 el ingreso por correo informa el bloqueo', CASE WHEN bloqueado = 1 AND bloqueado_hasta > GETDATE() THEN 1 ELSE 0 END FROM #auth;
DELETE #int; INSERT #int EXEC dbo.usp_Auth_RegistrarIntento @u_carlos, 1;
INSERT @r SELECT N'1.2 un ingreso exitoso limpia intentos y bloqueo',
    CASE WHEN (SELECT intentos_fallidos FROM USUARIOS WHERE id_usuario = @u_carlos) = 0
          AND (SELECT bloqueado_hasta FROM USUARIOS WHERE id_usuario = @u_carlos) IS NULL THEN 1 ELSE 0 END;

-- ---------------------------------------------------------------- contrasenas
CREATE TABLE #pw (id_usuario INT, debe_cambiar_password BIT);
INSERT #int EXEC dbo.usp_Auth_RegistrarIntento @u_carlos, 0;
INSERT #pw EXEC dbo.usp_Usuarios_CambiarPassword @u_carlos, N'$2b$12$temporal', 1;
INSERT @r SELECT N'1.2 restablecer obliga a cambiar la contrasena y limpia los intentos',
    CASE WHEN u.debe_cambiar_password = 1 AND u.password_hash = N'$2b$12$temporal' AND u.intentos_fallidos = 0
         THEN 1 ELSE 0 END FROM USUARIOS u WHERE u.id_usuario = @u_carlos;
DELETE #pw; INSERT #pw EXEC dbo.usp_Usuarios_CambiarPassword @u_carlos, N'$2b$12$propia', 0;
INSERT @r SELECT N'1.2 el cambio propio quita la obligacion', CASE WHEN debe_cambiar_password = 0 THEN 1 ELSE 0 END FROM #pw;
CREATE TABLE #cred (id_usuario INT, password_hash VARCHAR(255), estado VARCHAR(20), rol VARCHAR(50));
INSERT #cred EXEC dbo.usp_Usuarios_ObtenerCredencial @u_carlos;
INSERT @r SELECT N'1.2 la credencial devuelve el hash vigente', CASE WHEN password_hash = N'$2b$12$propia' AND rol = 'Cliente' THEN 1 ELSE 0 END FROM #cred;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Usuarios_CambiarPassword 99999, N'x', 0; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.2 usuario inexistente devuelve 50121', CASE WHEN @err = 50121 THEN 1 ELSE 0 END);

-- ---------------------------------------------------------------- empleados
CREATE TABLE #emp (id_empleado INT, codigo_empleado VARCHAR(20), id_usuario INT);
INSERT #emp EXEC dbo.usp_Empleados_Registrar N'Paula', N'Nuevo Smoke', N'Analista', @g_mk, N' Paula.Smoke@AtlanticCity.pe ', N'$2b$12$tmp';
DECLARE @esperado VARCHAR(20) = 'EMP' + RIGHT('000' + CAST(1 + (SELECT MAX(TRY_CAST(SUBSTRING(codigo_empleado, 4, 10) AS INT))
    FROM EMPLEADOS WHERE codigo_empleado LIKE 'EMP%' AND codigo_empleado <> (SELECT codigo_empleado FROM #emp)) AS VARCHAR(10)), 3);
INSERT @r SELECT N'1.2 el empleado nuevo recibe el siguiente codigo EMP###', CASE WHEN codigo_empleado = @esperado THEN 1 ELSE 0 END FROM #emp;
INSERT @r SELECT N'1.2 el empleado nuevo queda Activo, como Empleado y debe cambiar la contrasena',
    CASE WHEN u.estado = 'Activo' AND u.debe_cambiar_password = 1 AND r.nombre = 'Empleado' AND u.correo = 'paula.smoke@atlanticcity.pe'
         THEN 1 ELSE 0 END
    FROM #emp e INNER JOIN USUARIOS u ON u.id_usuario = e.id_usuario INNER JOIN ROLES r ON r.id_rol = u.ROLES_id_rol;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Empleados_Registrar N'X', N'Y', N'Z', @g_mk, N'cliente1@atlanticcity.pe', N'h'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.2 correo repetido devuelve 50102', CASE WHEN @err = 50102 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Empleados_Registrar N'X', N'Y', N'Z', 9999, N'otro.smoke@x.pe', N'h'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.2 gerencia inexistente devuelve 50124', CASE WHEN @err = 50124 THEN 1 ELSE 0 END);
CREATE TABLE #le (id_empleado INT, codigo_empleado VARCHAR(20), nombres VARCHAR(80), apellidos VARCHAR(100), cargo VARCHAR(50),
                  id_gerencia INT, gerencia VARCHAR(100), id_usuario INT, correo VARCHAR(100), estado VARCHAR(20),
                  bloqueado_por_intentos BIT, debe_cambiar_password BIT, total INT);
INSERT #le EXEC dbo.usp_Empleados_Listar @g_mk, N'Paula';
INSERT @r SELECT N'1.2 la lista filtra por gerencia y texto', CASE WHEN COUNT(*) = 1 AND MAX(gerencia) = 'Marketing' THEN 1 ELSE 0 END FROM #le;

-- ---------------------------------------------------------------- bloqueo de accesos
CREATE TABLE #est (id_usuario INT, estado VARCHAR(20), rol VARCHAR(50));
DECLARE @u_paula INT = (SELECT id_usuario FROM #emp);
INSERT #est EXEC dbo.usp_Usuarios_CambiarEstado @u_paula, 'Inactivo', @admin;
INSERT @r SELECT N'1.2 el Administrador bloquea a un empleado', CASE WHEN estado = 'Inactivo' THEN 1 ELSE 0 END FROM #est;
SET @err = 0; BEGIN TRY EXEC dbo.usp_Usuarios_CambiarEstado @admin, 'Inactivo', @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.2 el Administrador no puede bloquearse (50123)', CASE WHEN @err = 50123 THEN 1 ELSE 0 END);
SET @err = 0; BEGIN TRY EXEC dbo.usp_Usuarios_CambiarEstado @u_paula, 'Borrado', @admin; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'1.2 estado invalido devuelve 50122', CASE WHEN @err = 50122 THEN 1 ELSE 0 END);

-- ---------------------------------------------------------------- auditoria
CREATE TABLE #aud (id_auditoria INT);
INSERT #aud EXEC dbo.usp_Auditoria_Registrar @admin, N'Administrador', N'Registro de empleado', N'Empleado', N'EMP999', N'Prueba smoke';
INSERT #aud EXEC dbo.usp_Auditoria_Registrar NULL, N'Sistema externo', N'Uso de código de canje', N'Canje', N'AC-XXXX-XXXX', N'Ticket 1';
CREATE TABLE #la (id_auditoria INT, fecha DATETIME, id_usuario INT, actor NVARCHAR(150), accion NVARCHAR(60), entidad NVARCHAR(40),
                  id_entidad NVARCHAR(40), detalle NVARCHAR(400), total INT);
INSERT #la EXEC dbo.usp_Auditoria_Listar NULL, NULL, N'Registro de empleado';
INSERT @r SELECT N'1.2 la bitacora filtra por accion', CASE WHEN COUNT(*) >= 1 AND MIN(accion) = N'Registro de empleado' THEN 1 ELSE 0 END FROM #la;
DELETE #la; INSERT #la EXEC dbo.usp_Auditoria_Listar NULL, NULL, NULL, N'Sistema externo';
INSERT @r SELECT N'1.2 la bitacora acepta acciones sin usuario y filtra por texto',
    CASE WHEN COUNT(*) >= 1 AND MAX(id_usuario) IS NULL THEN 1 ELSE 0 END FROM #la;

-- ---------------------------------------------------------------- consentimiento
CREATE TABLE #reg (id_cliente INT, id_usuario INT);
INSERT #reg EXEC dbo.usp_Clientes_Registrar N'70000091', N'Con', N'Consentimiento', N'999000111', N'con.consent@x.pe', N'h', NULL,
    @consentimiento = 1;
INSERT @r SELECT N'1.2 el registro con consentimiento guarda la fecha',
    CASE WHEN c.fecha_consentimiento IS NOT NULL THEN 1 ELSE 0 END FROM #reg r INNER JOIN CLIENTES c ON c.id_cliente = r.id_cliente;
CREATE TABLE #imp (resultado VARCHAR(20), id_cliente INT);
INSERT #imp EXEC dbo.usp_Clientes_ImportarFila N'70000092', N'Sin', N'Consentimiento', N'999000112', N'sin.consent@x.pe';
DECLARE @sin INT = (SELECT id_cliente FROM #imp);
INSERT @r SELECT N'1.2 el cliente importado no tiene consentimiento',
    CASE WHEN fecha_consentimiento IS NULL THEN 1 ELSE 0 END FROM CLIENTES WHERE id_cliente = @sin;
CREATE TABLE #con (id_cliente INT, fecha_consentimiento DATETIME);
INSERT #con EXEC dbo.usp_Clientes_RegistrarConsentimiento @sin;
DECLARE @primera DATETIME = (SELECT fecha_consentimiento FROM #con);
DELETE #con; INSERT #con EXEC dbo.usp_Clientes_RegistrarConsentimiento @sin;
INSERT @r SELECT N'1.2 aceptar el consentimiento guarda la fecha y conserva la primera',
    CASE WHEN @primera IS NOT NULL AND fecha_consentimiento = @primera THEN 1 ELSE 0 END FROM #con;

-- ---------------------------------------------------------------- fin
ROLLBACK;

SELECT n, CASE ok WHEN 1 THEN 'OK   ' ELSE 'FALLA' END AS resultado, prueba FROM @r ORDER BY n;
DECLARE @fallas INT = (SELECT COUNT(*) FROM @r WHERE ok = 0);
IF @fallas > 0
BEGIN
    SET @txt = CONCAT(N'Pruebas de humo cuentas y seguridad: ', @fallas, N' falla(s).');
    THROW 59999, @txt, 1;
END
DECLARE @total INT = (SELECT COUNT(*) FROM @r);
PRINT CONCAT(N'Pruebas de humo cuentas y seguridad: ', @total, N' OK.');
