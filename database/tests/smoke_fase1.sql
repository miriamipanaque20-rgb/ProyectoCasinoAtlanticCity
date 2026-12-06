-- =====================================================================
-- smoke_fase1.sql
-- Pruebas de humo de los procedimientos de la fase 1 contra los datos demo.
-- Corre todo dentro de una transaccion que se deshace al final: la base
-- queda igual que antes (salvo la secuencia del numero de caso, que no
-- se revierte).
-- Ejecutar: .\database\desplegar_local.ps1 -Recrear -Pruebas
-- =====================================================================
SET NOCOUNT ON;
SET XACT_ABORT OFF;

DECLARE @r TABLE (n INT IDENTITY, prueba NVARCHAR(300), ok BIT);
DECLARE @err INT, @id INT, @id2 INT, @txt NVARCHAR(400);

BEGIN TRAN;

-- ---------------------------------------------------------------- 2.1
CREATE TABLE #auth (id_usuario INT, correo VARCHAR(100), password_hash VARCHAR(255), estado VARCHAR(20),
                    bloqueado_hasta DATETIME, bloqueado BIT, debe_cambiar_password BIT,
                    rol VARCHAR(50), id_cliente INT, nombres VARCHAR(80), apellidos VARCHAR(100), fecha_consentimiento DATETIME);
INSERT #auth EXEC dbo.usp_Auth_ObtenerUsuarioPorCorreo N'  CLIENTE1@AtlanticCity.pe ';
INSERT @r SELECT N'2.1 login por correo ignora mayusculas y espacios y devuelve hash y rol Cliente',
    CASE WHEN COUNT(*) = 1 AND MAX(rol) = 'Cliente' AND MAX(password_hash) LIKE '$2b$12$%' AND MAX(estado) = 'Activo'
         AND MAX(id_cliente) IS NOT NULL THEN 1 ELSE 0 END FROM #auth;
DELETE #auth;
INSERT #auth EXEC dbo.usp_Auth_ObtenerUsuarioPorCorreo N'admin@atlanticcity.pe';
INSERT @r SELECT N'2.1 el administrador se obtiene por correo sin id_cliente',
    CASE WHEN COUNT(*) = 1 AND MAX(rol) = 'Administrador' AND MAX(id_cliente) IS NULL THEN 1 ELSE 0 END FROM #auth;
DELETE #auth;
INSERT #auth EXEC dbo.usp_Auth_ObtenerUsuarioPorCorreo N'noexiste@atlanticcity.pe';
INSERT @r SELECT N'2.1 correo inexistente no devuelve filas', CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END FROM #auth;

CREATE TABLE #emp (id_usuario INT, correo VARCHAR(100), password_hash VARCHAR(255), estado VARCHAR(20),
                   bloqueado_hasta DATETIME, bloqueado BIT, debe_cambiar_password BIT, rol VARCHAR(50),
                   id_empleado INT, codigo_empleado VARCHAR(20), nombres VARCHAR(80), apellidos VARCHAR(100),
                   cargo VARCHAR(50), id_gerencia INT, gerencia VARCHAR(100));
DECLARE @g_sc INT = (SELECT id_gerencia FROM GERENCIAS WHERE nombre = 'Servicio al Cliente');
DECLARE @g_op INT = (SELECT id_gerencia FROM GERENCIAS WHERE nombre = 'Operaciones');
INSERT #emp EXEC dbo.usp_Auth_ObtenerEmpleadoPorCodigo N'EMP002', @g_sc;
INSERT @r SELECT N'2.1 EMP002 con su gerencia devuelve rol Empleado, gerencia y hash',
    CASE WHEN COUNT(*) = 1 AND MAX(rol) = 'Empleado' AND MAX(gerencia) = 'Servicio al Cliente'
         AND MAX(password_hash) LIKE '$2b$12$%' THEN 1 ELSE 0 END FROM #emp;
DELETE #emp;
INSERT #emp EXEC dbo.usp_Auth_ObtenerEmpleadoPorCodigo N'EMP002', @g_op;
INSERT @r SELECT N'2.1 EMP002 con otra gerencia no devuelve filas', CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END FROM #emp;

CREATE TABLE #estado (id_usuario INT, estado VARCHAR(20), rol VARCHAR(50));
INSERT #estado EXEC dbo.usp_Auth_ObtenerEstadoUsuario 1;
INSERT @r SELECT N'2.1 estado del usuario 1 es Activo', CASE WHEN MAX(estado) = 'Activo' THEN 1 ELSE 0 END FROM #estado;

CREATE TABLE #cat (id INT, nombre VARCHAR(100));
INSERT #cat EXEC dbo.usp_Catalogos_ListarGerencias;
INSERT @r SELECT N'2.1 catalogo de gerencias tiene 6 filas', CASE WHEN COUNT(*) = 6 THEN 1 ELSE 0 END FROM #cat;
DELETE #cat;
INSERT #cat EXEC dbo.usp_Catalogos_ListarCategoriasIncidencia;
-- 6 desde el cambio cuentas-y-seguridad (categoria Datos personales, Ley 29733)
INSERT @r SELECT N'2.1 catalogo de categorias tiene 6 filas', CASE WHEN COUNT(*) = 6 THEN 1 ELSE 0 END FROM #cat;

-- ---------------------------------------------------------------- 2.2
CREATE TABLE #perfil (id_cliente INT, dni VARCHAR(15), nombres VARCHAR(80), apellidos VARCHAR(100), telefono VARCHAR(20),
                      correo VARCHAR(100), fecha_registro DATE, id_usuario INT, estado VARCHAR(20), segmento VARCHAR(50),
                      saldo INT, id_referente INT, dni_referente VARCHAR(15), nombre_referente VARCHAR(200));
CREATE TABLE #buscar (id_cliente INT, dni VARCHAR(15), nombres VARCHAR(80), apellidos VARCHAR(100), telefono VARCHAR(20),
                      correo VARCHAR(100), fecha_registro DATE, estado VARCHAR(20), segmento VARCHAR(50), saldo INT, total INT);
CREATE TABLE #reg (id_cliente INT, id_usuario INT);
DECLARE @carlos INT = (SELECT id_cliente FROM CLIENTES WHERE dni = '74125896');
DECLARE @clientes_antes INT;

INSERT #reg EXEC dbo.usp_Clientes_Registrar N'70000001', N'Ana', N'Prueba Smoke', N'999000111',
    N'Ana.Smoke@Correo.pe', N'$2b$12$hashdeprueba', N'74125896';
DECLARE @nuevo INT = (SELECT id_cliente FROM #reg);
INSERT #perfil EXEC dbo.usp_Clientes_ObtenerPerfil @nuevo;
INSERT @r SELECT N'2.2 registro: segmento Bronce, saldo 100, referente Carlos, correo en minusculas, fecha de hoy',
    CASE WHEN segmento = 'Bronce' AND saldo = 100 AND id_referente = @carlos AND correo = 'ana.smoke@correo.pe'
         AND fecha_registro = CAST(GETDATE() AS DATE) AND estado = 'Activo' THEN 1 ELSE 0 END FROM #perfil;
INSERT @r SELECT N'2.2 registro: el usuario nuevo tiene rol Cliente',
    CASE WHEN r.nombre = 'Cliente' THEN 1 ELSE 0 END
    FROM #reg x JOIN USUARIOS u ON u.id_usuario = x.id_usuario JOIN ROLES r ON r.id_rol = u.ROLES_id_rol;

SET @clientes_antes = (SELECT COUNT(*) FROM CLIENTES);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Clientes_Registrar N'74125896', N'X', N'Y', N'1', N'otro@correo.pe', N'h', NULL; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 DNI repetido devuelve 50101', CASE WHEN @err = 50101 THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Clientes_Registrar N'70000002', N'X', N'Y', N'1', N'CLIENTE1@atlanticcity.pe', N'h', NULL; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 correo repetido (con mayusculas) devuelve 50102', CASE WHEN @err = 50102 THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Clientes_Registrar N'70000003', N'X', N'Y', N'1', N'nuevo3@correo.pe', N'h', N'00000000'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 referente inexistente devuelve 50103', CASE WHEN @err = 50103 THEN 1 ELSE 0 END);
INSERT @r VALUES (N'2.2 los registros fallidos no dejan cambios',
    CASE WHEN (SELECT COUNT(*) FROM CLIENTES) = @clientes_antes
          AND NOT EXISTS (SELECT 1 FROM USUARIOS WHERE correo IN ('otro@correo.pe', 'nuevo3@correo.pe'))
          AND @@TRANCOUNT = 1 THEN 1 ELSE 0 END);

EXEC dbo.usp_Clientes_Actualizar @nuevo, N'Ana', N'Prueba Smoke', N'988777666', N'ana.smoke@correo.pe';
INSERT @r VALUES (N'2.2 actualizar telefono',
    CASE WHEN (SELECT telefono FROM CLIENTES WHERE id_cliente = @nuevo) = '988777666' THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Clientes_Actualizar @nuevo, N'Ana', N'P', N'1', N'cliente2@atlanticcity.pe'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 actualizar con correo de otro usuario devuelve 50102', CASE WHEN @err = 50102 THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Clientes_Actualizar -1, N'A', N'B', N'1', N'x@x.pe'; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.2 actualizar cliente inexistente devuelve 50104', CASE WHEN @err = 50104 THEN 1 ELSE 0 END);

INSERT #buscar EXEC dbo.usp_Clientes_Buscar N'Ramirez';
INSERT @r SELECT N'2.2 buscar "Ramirez" encuentra a Carlos',
    CASE WHEN COUNT(*) = 1 AND MAX(id_cliente) = @carlos AND MAX(total) = 1 AND MAX(segmento) = 'Oro' THEN 1 ELSE 0 END FROM #buscar;
DELETE #buscar;
INSERT #buscar EXEC dbo.usp_Clientes_Buscar N'72845963';
INSERT @r SELECT N'2.2 buscar por DNI completo', CASE WHEN COUNT(*) = 1 THEN 1 ELSE 0 END FROM #buscar;
DELETE #buscar;
INSERT #buscar EXEC dbo.usp_Clientes_Buscar N'%';
INSERT @r SELECT N'2.2 buscar "%" se trata como texto literal', CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END FROM #buscar;
DELETE #buscar;
INSERT #buscar EXEC dbo.usp_Clientes_Buscar NULL, 1, 2;
INSERT @r SELECT N'2.2 buscar sin texto pagina de a 2 y total 3', CASE WHEN COUNT(*) = 2 AND MAX(total) = 3 THEN 1 ELSE 0 END FROM #buscar;

DELETE #perfil;
INSERT #perfil EXEC dbo.usp_Clientes_ObtenerPorUsuario @id_usuario = 2;
INSERT @r SELECT N'2.2 perfil por usuario de cliente1 (Oro, saldo 70)',
    CASE WHEN COUNT(*) = 1 AND MAX(segmento) = 'Oro' AND MAX(saldo) = 70 THEN 1 ELSE 0 END FROM #perfil;

-- ---------------------------------------------------------------- 2.3
CREATE TABLE #visita (id_visita INT, puntos_otorgados INT, id_referente INT, puntos_referente INT);
CREATE TABLE #saldo (saldo INT);
CREATE TABLE #mov (id_movimiento INT, fecha DATETIME, concepto VARCHAR(150), tipo_movimiento VARCHAR(30), puntos INT,
                   saldo INT, total INT);
CREATE TABLE #visitas (id_visita INT, fecha_visita DATETIME, estado VARCHAR(20), juego VARCHAR(100), empleado VARCHAR(200),
                       total INT);
DECLARE @ruleta INT = (SELECT id_juego FROM JUEGOS WHERE nombre = 'Ruleta');
DECLARE @emp002 INT = (SELECT id_empleado FROM EMPLEADOS WHERE codigo_empleado = 'EMP002');

INSERT #visita EXEC dbo.usp_Visitas_Registrar @nuevo, @emp002, @ruleta;
INSERT @r SELECT N'2.3 primera visita del referido: +50 al cliente y +200 al referente',
    CASE WHEN puntos_otorgados = 50 AND puntos_referente = 200 AND id_referente = @carlos THEN 1 ELSE 0 END FROM #visita;
DECLARE @visita1 INT = (SELECT id_visita FROM #visita);
DELETE #visita;
INSERT #visita EXEC dbo.usp_Visitas_Registrar @nuevo, @emp002, NULL;
INSERT @r SELECT N'2.3 segunda visita el mismo dia: se registra sin puntos y sin bono de referido',
    CASE WHEN id_visita IS NOT NULL AND puntos_otorgados = 0 AND puntos_referente = 0 THEN 1 ELSE 0 END FROM #visita;
INSERT @r VALUES (N'2.3 el movimiento del referente queda vinculado a la visita del referido',
    CASE WHEN EXISTS (SELECT 1 FROM MOVIMIENTOS_PUNTOS WHERE CLIENTES_id_cliente = @carlos
                      AND concepto = 'Cliente referido' AND puntos = 200 AND VISITAS_id_visita = @visita1) THEN 1 ELSE 0 END);

INSERT #saldo EXEC dbo.usp_Puntos_ObtenerSaldo @nuevo;
INSERT @r SELECT N'2.3 saldo del referido: 100 + 50 = 150', CASE WHEN saldo = 150 THEN 1 ELSE 0 END FROM #saldo;
DELETE #saldo;
INSERT #saldo EXEC dbo.usp_Puntos_ObtenerSaldo @carlos;
INSERT @r SELECT N'2.3 saldo del referente: 100 - 30 + 200 = 270', CASE WHEN saldo = 270 THEN 1 ELSE 0 END FROM #saldo;

SET @err = 0;
BEGIN TRY EXEC dbo.usp_Visitas_Registrar -1, NULL, NULL; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.3 visita de cliente inexistente devuelve 50201', CASE WHEN @err = 50201 THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Visitas_Registrar @nuevo, NULL, -1; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.3 visita con juego inexistente devuelve 50202', CASE WHEN @err = 50202 THEN 1 ELSE 0 END);

INSERT #mov EXEC dbo.usp_Puntos_ListarMovimientos @carlos;
INSERT @r SELECT N'2.3 historial: 3 movimientos del mas reciente al mas antiguo con saldo acumulado',
    CASE WHEN COUNT(*) = 3
          AND (SELECT TOP 1 saldo FROM #mov ORDER BY fecha DESC, id_movimiento DESC) = 270
          AND (SELECT TOP 1 saldo FROM #mov ORDER BY fecha, id_movimiento) = 100 THEN 1 ELSE 0 END FROM #mov;
DELETE #mov;
INSERT #mov EXEC dbo.usp_Puntos_ListarMovimientos @carlos, NULL, NULL, N'Canje';
INSERT @r SELECT N'2.3 filtro por tipo Canje: 1 fila con saldo acumulado 70 (incluye lo filtrado)',
    CASE WHEN COUNT(*) = 1 AND MAX(puntos) = -30 AND MAX(saldo) = 70 AND MAX(total) = 1 THEN 1 ELSE 0 END FROM #mov;
DELETE #mov;
INSERT #mov EXEC dbo.usp_Puntos_ListarMovimientos @carlos, '2026-11-01', '2026-11-02';
INSERT @r SELECT N'2.3 filtro por fechas incluye el dia final completo',
    CASE WHEN COUNT(*) = 1 AND MAX(concepto) = 'Visita a sala' THEN 1 ELSE 0 END FROM #mov;
DELETE #mov;
INSERT #mov EXEC dbo.usp_Puntos_ListarMovimientos @carlos, NULL, NULL, NULL, N'referido';
INSERT @r SELECT N'2.3 filtro por concepto', CASE WHEN COUNT(*) = 1 AND MAX(puntos) = 200 THEN 1 ELSE 0 END FROM #mov;
DELETE #mov;
INSERT #mov EXEC dbo.usp_Puntos_ListarMovimientos @carlos, NULL, NULL, NULL, NULL, 2, 2;
INSERT @r SELECT N'2.3 paginacion: pagina 2 de a 2 trae el movimiento mas antiguo',
    CASE WHEN COUNT(*) = 1 AND MAX(total) = 3 AND MAX(saldo) = 100 THEN 1 ELSE 0 END FROM #mov;

INSERT #visitas EXEC dbo.usp_Visitas_ListarPorCliente @nuevo;
INSERT @r SELECT N'2.3 historial de visitas con juego y empleado',
    CASE WHEN COUNT(*) = 2 AND MAX(juego) = 'Ruleta' AND MAX(empleado) = 'Lucia Castillo Vega' THEN 1 ELSE 0 END FROM #visitas;

-- ---------------------------------------------------------------- 2.4
CREATE TABLE #promo (id_promocion INT, codigo VARCHAR(20), nombre VARCHAR(100), descripcion VARCHAR(500), descuento DECIMAL(5,2),
                     puntos_requeridos INT, fecha_inicio DATE, fecha_fin DATE, cupos_disponibles INT, puntos_faltantes INT,
                     ya_canjeada BIT, aplica_a VARCHAR(30), tope_descuento DECIMAL(10, 2), juego VARCHAR(100));
INSERT #promo EXEC dbo.usp_Promociones_ListarDisponibles @carlos;
INSERT @r SELECT N'2.4 cliente Oro ve PROMO001 y PROMO003 pero no PROMO002',
    CASE WHEN COUNT(*) = 2 AND SUM(CASE WHEN codigo IN ('PROMO001', 'PROMO003') THEN 1 ELSE 0 END) = 2 THEN 1 ELSE 0 END FROM #promo;
INSERT @r SELECT N'2.4 cupos disponibles de PROMO001: 100 - 1 canje = 99',
    CASE WHEN cupos_disponibles = 99 THEN 1 ELSE 0 END FROM #promo WHERE codigo = 'PROMO001';
INSERT @r SELECT N'2.4 puntos faltantes de PROMO001: 500 - 270 = 230 y 0 en PROMO003',
    CASE WHEN SUM(CASE WHEN codigo = 'PROMO001' AND puntos_faltantes = 230 THEN 1
                       WHEN codigo = 'PROMO003' AND puntos_faltantes = 0 THEN 1 ELSE 0 END) = 2 THEN 1 ELSE 0 END FROM #promo;
DELETE #promo;
INSERT #promo EXEC dbo.usp_Promociones_ListarDisponibles @nuevo;
INSERT @r SELECT N'2.4 cliente Bronce solo ve PROMO003',
    CASE WHEN COUNT(*) = 1 AND MAX(codigo) = 'PROMO003' THEN 1 ELSE 0 END FROM #promo;
UPDATE PROMOCIONES SET fecha_fin = DATEADD(DAY, -1, CAST(GETDATE() AS DATE)) WHERE codigo = 'PROMO003';
DELETE #promo;
INSERT #promo EXEC dbo.usp_Promociones_ListarDisponibles @nuevo;
INSERT @r SELECT N'2.4 una promocion vencida no aparece', CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END FROM #promo;

-- ---------------------------------------------------------------- 2.5
-- Requiere una base recien desplegada (desplegar_local.ps1 -Recrear -Pruebas):
-- la secuencia del numero de caso no se revierte con el ROLLBACK final.
CREATE TABLE #caso (id_incidencia INT, numero_caso VARCHAR(20));
CREATE TABLE #det (id_incidencia INT, numero_caso VARCHAR(20), tipo VARCHAR(20), id_categoria INT, categoria VARCHAR(60),
                   asunto VARCHAR(150), descripcion VARCHAR(500), estado VARCHAR(20), respuesta_solucion VARCHAR(500),
                   fecha_registro DATETIME, fecha_cierre DATETIME, id_cliente INT, cliente VARCHAR(200), dni_cliente VARCHAR(15),
                   id_responsable INT, responsable VARCHAR(200));
CREATE TABLE #hist (id_historial INT, estado_anterior VARCHAR(20), estado_nuevo VARCHAR(20), comentario VARCHAR(500),
                    fecha_cambio DATETIME, empleado VARCHAR(200), tipo VARCHAR(20), es_cliente BIT, cliente VARCHAR(200));
CREATE TABLE #lista (id_incidencia INT, numero_caso VARCHAR(20), tipo VARCHAR(20), categoria VARCHAR(60), asunto VARCHAR(150),
                     estado VARCHAR(20), fecha_registro DATETIME, fecha_cierre DATETIME, id_cliente INT, cliente VARCHAR(200),
                     responsable VARCHAR(200), total INT);
CREATE TABLE #mis (id_incidencia INT, numero_caso VARCHAR(20), tipo VARCHAR(20), categoria VARCHAR(60), asunto VARCHAR(150),
                   estado VARCHAR(20), fecha_registro DATETIME, fecha_cierre DATETIME, total INT);
CREATE TABLE #resumen (casos_abiertos INT, resueltos_mes INT, horas_promedio DECIMAL(10, 1));
CREATE TABLE #adj (id_adjunto INT, nombre_archivo VARCHAR(255), tipo_archivo VARCHAR(10), fecha_carga DATETIME);
CREATE TABLE #adj1 (id_adjunto INT, id_incidencia INT, id_cliente INT, nombre_archivo VARCHAR(255), tipo_archivo VARCHAR(10),
                    ruta_url VARCHAR(500));
DECLARE @cat_puntos INT = (SELECT id_categoria FROM CATEGORIAS_INCIDENCIAS WHERE nombre = 'Problemas con puntos');
DECLARE @max_caso INT = (SELECT MAX(CAST(SUBSTRING(numero_caso, 4, 20) AS INT)) FROM INCIDENCIAS);
DECLARE @casos_antes INT = (SELECT COUNT(*) FROM INCIDENCIAS);

INSERT #caso EXEC dbo.usp_Incidencias_Registrar @nuevo, N'Solicitud', @cat_puntos, N'Consulta sobre puntos de mi visita',
    N'No veo reflejados los puntos de mi visita.',
    N'[{"nombre":"comprobante-visita.pdf","tipo":"PDF","ruta":"a1.pdf"},{"nombre":"foto.png","tipo":"png","ruta":"b2.png"}]';
SET @id = (SELECT id_incidencia FROM #caso);
INSERT @r SELECT N'2.5 numero del caso nuevo: AC-1044 (sigue al mas alto existente)',
    CASE WHEN numero_caso = 'AC-1044' AND @max_caso = 1043 THEN 1 ELSE 0 END FROM #caso;
INSERT #det EXEC dbo.usp_Incidencias_ObtenerDetalle @id;
INSERT @r SELECT N'2.5 caso nuevo en Pendiente, sin responsable y con fecha de registro',
    CASE WHEN estado = 'Pendiente' AND id_responsable IS NULL AND fecha_registro IS NOT NULL AND id_cliente = @nuevo
         THEN 1 ELSE 0 END FROM #det;
INSERT #adj EXEC dbo.usp_Adjuntos_ListarPorIncidencia @id;
INSERT @r SELECT N'2.5 el caso tiene sus 2 adjuntos (tipo en mayusculas)',
    CASE WHEN COUNT(*) = 2 AND SUM(CASE WHEN tipo_archivo IN ('PDF', 'PNG') THEN 1 ELSE 0 END) = 2 THEN 1 ELSE 0 END FROM #adj;
DECLARE @id_adj INT = (SELECT MIN(id_adjunto) FROM #adj);
INSERT #adj1 EXEC dbo.usp_Adjuntos_Obtener @id_adj;
INSERT @r SELECT N'2.5 obtener adjunto devuelve el cliente dueno y la ruta',
    CASE WHEN id_cliente = @nuevo AND ruta_url = 'a1.pdf' THEN 1 ELSE 0 END FROM #adj1;

DELETE #caso;
INSERT #caso EXEC dbo.usp_Incidencias_Registrar @carlos, N'Queja', @cat_puntos, N'Otro caso', N'Detalle', NULL;
SET @id2 = (SELECT id_incidencia FROM #caso);
INSERT @r SELECT N'2.5 el siguiente caso recibe AC-1045', CASE WHEN numero_caso = 'AC-1045' THEN 1 ELSE 0 END FROM #caso;

SET @casos_antes = (SELECT COUNT(*) FROM INCIDENCIAS);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Incidencias_Registrar @nuevo, N'Queja', @cat_puntos, N'A', N'B',
    N'[{"nombre":"1.pdf","tipo":"PDF","ruta":"1"},{"nombre":"2.pdf","tipo":"PDF","ruta":"2"},{"nombre":"3.pdf","tipo":"PDF","ruta":"3"},{"nombre":"4.pdf","tipo":"PDF","ruta":"4"}]';
END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.5 cuatro adjuntos devuelve 50402', CASE WHEN @err = 50402 THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Incidencias_Registrar @nuevo, N'Queja', @cat_puntos, N'A', N'B',
    N'[{"nombre":"virus.exe","tipo":"EXE","ruta":"x"}]'; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.5 adjunto con tipo no permitido devuelve 50403', CASE WHEN @err = 50403 THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Incidencias_Registrar @nuevo, N'Queja', @cat_puntos, N'   ', N'B', NULL; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.5 asunto vacio devuelve 50304', CASE WHEN @err = 50304 THEN 1 ELSE 0 END);
SET @err = 0;
SET @txt = REPLICATE(N'a', 151);
BEGIN TRY EXEC dbo.usp_Incidencias_Registrar @nuevo, N'Queja', @cat_puntos, @txt, N'B', NULL; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.5 asunto de 151 caracteres devuelve 50305', CASE WHEN @err = 50305 THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Incidencias_Registrar @nuevo, N'Reclamo', @cat_puntos, N'A', N'B', NULL; END TRY
BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.5 tipo no valido devuelve 50302', CASE WHEN @err = 50302 THEN 1 ELSE 0 END);
INSERT @r VALUES (N'2.5 los registros fallidos no crean casos',
    CASE WHEN (SELECT COUNT(*) FROM INCIDENCIAS) = @casos_antes AND @@TRANCOUNT = 1 THEN 1 ELSE 0 END);

EXEC dbo.usp_Incidencias_CambiarEstado @id, N'En proceso', @emp002, NULL, N'Revisando el movimiento';
DELETE #det; INSERT #det EXEC dbo.usp_Incidencias_ObtenerDetalle @id;
INSERT @r SELECT N'2.5 Pendiente -> En proceso asigna a EMP002 como responsable',
    CASE WHEN estado = 'En proceso' AND id_responsable = @emp002 THEN 1 ELSE 0 END FROM #det;
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Incidencias_CambiarEstado @id, N'Pendiente', @emp002; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.5 retroceder a Pendiente devuelve 50310', CASE WHEN @err = 50310 THEN 1 ELSE 0 END);
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Incidencias_CambiarEstado @id, N'Resuelta', @emp002, N'  '; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.5 resolver sin solucion devuelve 50311', CASE WHEN @err = 50311 THEN 1 ELSE 0 END);
EXEC dbo.usp_Incidencias_CambiarEstado @id, N'Resuelta', @emp002, N'Se abonaron los puntos faltantes.';
DELETE #det; INSERT #det EXEC dbo.usp_Incidencias_ObtenerDetalle @id;
INSERT @r SELECT N'2.5 resolver guarda la solucion y la fecha de cierre',
    CASE WHEN estado = 'Resuelta' AND respuesta_solucion = 'Se abonaron los puntos faltantes.' AND fecha_cierre IS NOT NULL
         THEN 1 ELSE 0 END FROM #det;
SET @err = 0;
BEGIN TRY EXEC dbo.usp_Incidencias_CambiarEstado @id, N'En proceso', @emp002; END TRY BEGIN CATCH SET @err = ERROR_NUMBER(); END CATCH
INSERT @r VALUES (N'2.5 un caso Resuelta no cambia de estado (50309)', CASE WHEN @err = 50309 THEN 1 ELSE 0 END);
INSERT #hist EXEC dbo.usp_Incidencias_ObtenerHistorial @id;
INSERT @r SELECT N'2.5 historial: registro, En proceso y Resuelta en orden, con empleado',
    CASE WHEN COUNT(*) = 3
          AND (SELECT TOP 1 estado_nuevo FROM #hist ORDER BY fecha_cambio, id_historial) = 'Pendiente'
          AND (SELECT TOP 1 estado_nuevo FROM #hist ORDER BY fecha_cambio DESC, id_historial DESC) = 'Resuelta'
          AND SUM(CASE WHEN empleado = 'Lucia Castillo Vega' THEN 1 ELSE 0 END) = 2 THEN 1 ELSE 0 END FROM #hist;

EXEC dbo.usp_Incidencias_CambiarEstado @id2, N'Resuelta', NULL, N'Resuelto por el administrador.';
DELETE #det; INSERT #det EXEC dbo.usp_Incidencias_ObtenerDetalle @id2;
INSERT @r SELECT N'2.5 el Administrador (sin empleado) resuelve sin cambiar el responsable',
    CASE WHEN estado = 'Resuelta' AND id_responsable IS NULL THEN 1 ELSE 0 END FROM #det;

DELETE #det; INSERT #det EXEC dbo.usp_Incidencias_ObtenerDetalle @id, @carlos;
INSERT @r SELECT N'2.5 detalle de un caso ajeno no devuelve filas', CASE WHEN COUNT(*) = 0 THEN 1 ELSE 0 END FROM #det;
INSERT #mis EXEC dbo.usp_Incidencias_ListarPorCliente @nuevo;
INSERT @r SELECT N'2.5 mis casos del cliente: 1 caso', CASE WHEN COUNT(*) = 1 AND MAX(numero_caso) = 'AC-1044' THEN 1 ELSE 0 END FROM #mis;
INSERT #lista EXEC dbo.usp_Incidencias_Listar N'Pendiente';
INSERT @r SELECT N'2.5 bandeja filtrada por Pendiente', CASE WHEN COUNT(*) = 1 AND MAX(numero_caso) = 'AC-1043' THEN 1 ELSE 0 END FROM #lista;
DELETE #lista; INSERT #lista EXEC dbo.usp_Incidencias_Listar NULL, NULL, NULL, N'Prueba Smoke';
INSERT @r SELECT N'2.5 bandeja buscando por nombre del cliente', CASE WHEN COUNT(*) = 1 AND MAX(id_incidencia) = @id THEN 1 ELSE 0 END FROM #lista;
DELETE #lista; INSERT #lista EXEC dbo.usp_Incidencias_Listar NULL, NULL, NULL, NULL, 1, 5;
INSERT @r SELECT N'2.5 los recientes vienen del mas nuevo al mas antiguo',
    CASE WHEN COUNT(*) = 4 AND (SELECT TOP 1 numero_caso FROM #lista ORDER BY fecha_registro DESC, id_incidencia DESC) = 'AC-1045'
         THEN 1 ELSE 0 END FROM #lista;
INSERT #resumen EXEC dbo.usp_Incidencias_ObtenerResumen;
INSERT @r SELECT N'2.5 resumen: casos abiertos y resueltos del mes',
    CASE WHEN casos_abiertos = (SELECT COUNT(*) FROM INCIDENCIAS WHERE estado IN ('Pendiente', 'En proceso'))
          AND resueltos_mes = (SELECT COUNT(*) FROM INCIDENCIAS WHERE estado = 'Resuelta'
                               AND fecha_cierre >= DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1))
          AND resueltos_mes >= 2 AND horas_promedio IS NOT NULL THEN 1 ELSE 0 END FROM #resumen;


-- ---------------------------------------------------------------- fin
ROLLBACK;

SELECT n, CASE ok WHEN 1 THEN 'OK   ' ELSE 'FALLA' END AS resultado, prueba FROM @r ORDER BY n;
DECLARE @fallas INT = (SELECT COUNT(*) FROM @r WHERE ok = 0);
IF @fallas > 0
BEGIN
    SET @txt = CONCAT(N'Pruebas de humo: ', @fallas, N' falla(s).');
    THROW 59999, @txt, 1;
END
DECLARE @total INT = (SELECT COUNT(*) FROM @r);
PRINT CONCAT(N'Pruebas de humo: ', @total, N' OK.');
