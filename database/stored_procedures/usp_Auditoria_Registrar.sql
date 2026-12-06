-- Registra una accion sensible en la bitacora, cambio `cuentas-y-seguridad` (H14).
-- @id_usuario NULL para acciones de sistemas externos (por ejemplo, la caja).
CREATE OR ALTER PROCEDURE dbo.usp_Auditoria_Registrar
    @id_usuario INT = NULL,
    @actor      NVARCHAR(150),
    @accion     NVARCHAR(60),
    @entidad    NVARCHAR(40) = NULL,
    @id_entidad NVARCHAR(40) = NULL,
    @detalle    NVARCHAR(400) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AUDITORIA (USUARIOS_id_usuario, actor, accion, entidad, id_entidad, detalle)
    VALUES (@id_usuario, LEFT(@actor, 150), LEFT(@accion, 60), LEFT(@entidad, 40), LEFT(@id_entidad, 40), LEFT(@detalle, 400));
    SELECT CAST(SCOPE_IDENTITY() AS INT) AS id_auditoria;
END
GO
