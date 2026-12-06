-- Datos para el ingreso de empleados: el codigo debe pertenecer a la gerencia indicada.
-- Sin filas si el codigo no existe o es de otra gerencia.
CREATE OR ALTER PROCEDURE dbo.usp_Auth_ObtenerEmpleadoPorCodigo
    @codigo_empleado NVARCHAR(20),
    @id_gerencia     INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT
        u.id_usuario,
        u.correo,
        u.password_hash,
        u.estado,
        u.bloqueado_hasta,
        CAST(CASE WHEN u.bloqueado_hasta > GETDATE() THEN 1 ELSE 0 END AS BIT) AS bloqueado,
        u.debe_cambiar_password,
        r.nombre        AS rol,
        e.id_empleado,
        e.codigo_empleado,
        e.nombres,
        e.apellidos,
        e.cargo,
        g.id_gerencia,
        g.nombre        AS gerencia
    FROM EMPLEADOS e
    INNER JOIN USUARIOS u  ON u.id_usuario = e.USUARIOS_id_usuario
    INNER JOIN ROLES r     ON r.id_rol = u.ROLES_id_rol
    INNER JOIN GERENCIAS g ON g.id_gerencia = e.GERENCIAS_id_gerencia
    WHERE e.codigo_empleado = LTRIM(RTRIM(@codigo_empleado))
      AND e.GERENCIAS_id_gerencia = @id_gerencia;
END
GO
