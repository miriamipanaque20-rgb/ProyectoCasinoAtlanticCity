-- Registra un cliente (RF01, Anexo 6.2): usuario con rol Cliente, cliente,
-- segmento inicial Bronce y bono de bienvenida de 100 puntos, todo en una
-- transaccion. El hash de la contrasena lo genera el backend.
-- @estado_usuario: 'Inactivo' para los clientes importados por CSV (Anexo 6.5), que no
-- tienen acceso hasta que se les asigna contrasena. Con @devolver = 0 no devuelve filas
-- (para llamarlo desde otro procedimiento) y los ids salen por los parametros OUTPUT.
-- Errores: 50101 DNI repetido, 50102 correo repetido, 50103 referente inexistente.
CREATE OR ALTER PROCEDURE dbo.usp_Clientes_Registrar
    @dni           NVARCHAR(15),
    @nombres       NVARCHAR(80),
    @apellidos     NVARCHAR(100),
    @telefono      NVARCHAR(20),
    @correo        NVARCHAR(100),
    @password_hash NVARCHAR(255),
    @dni_referente NVARCHAR(15) = NULL,
    @estado_usuario VARCHAR(20) = 'Activo',
    @devolver      BIT = 1,
    @id_cliente_out INT = NULL OUTPUT,
    @consentimiento BIT = 0   -- aceptacion del tratamiento de datos personales (Ley 29733)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @BONO_BIENVENIDA INT = 100;   -- Anexo 6.2
    DECLARE @tc INT = @@TRANCOUNT;

    SET @dni = LTRIM(RTRIM(@dni));
    SET @correo = LOWER(LTRIM(RTRIM(@correo)));
    SET @dni_referente = NULLIF(LTRIM(RTRIM(@dni_referente)), '');

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Clientes_Registrar;

        IF EXISTS (SELECT 1 FROM CLIENTES WITH (UPDLOCK, HOLDLOCK) WHERE dni = @dni)
            THROW 50101, N'Ya existe un cliente con ese DNI', 1;
        IF EXISTS (SELECT 1 FROM USUARIOS WITH (UPDLOCK, HOLDLOCK) WHERE correo = @correo)
            THROW 50102, N'Ese correo ya está registrado', 1;

        DECLARE @id_referente INT = NULL;
        IF @dni_referente IS NOT NULL
        BEGIN
            SELECT @id_referente = id_cliente FROM CLIENTES WHERE dni = @dni_referente;
            IF @id_referente IS NULL
                THROW 50103, N'No existe un cliente con el DNI del referente', 1;
        END

        INSERT INTO USUARIOS (correo, password_hash, estado, ROLES_id_rol)
        SELECT @correo, @password_hash, @estado_usuario, id_rol FROM ROLES WHERE nombre = 'Cliente';
        DECLARE @id_usuario INT = SCOPE_IDENTITY();

        INSERT INTO CLIENTES (dni, nombres, apellidos, telefono, fecha_registro, USUARIOS_id_usuario, CLIENTES_id_referente,
                              fecha_consentimiento)
        VALUES (@dni, LTRIM(RTRIM(@nombres)), LTRIM(RTRIM(@apellidos)), LTRIM(RTRIM(@telefono)),
                CAST(GETDATE() AS DATE), @id_usuario, @id_referente,
                CASE WHEN @consentimiento = 1 THEN GETDATE() END);
        DECLARE @id_cliente INT = SCOPE_IDENTITY();

        INSERT INTO CLIENTE_SEGMENTO (fecha_inicio, fecha_fin, CLIENTES_id_cliente, SEGMENTOS_id_segmento)
        SELECT CAST(GETDATE() AS DATE), NULL, @id_cliente, id_segmento FROM SEGMENTOS WHERE nombre = 'Bronce';

        INSERT INTO MOVIMIENTOS_PUNTOS (tipo_movimiento, concepto, puntos, fecha, CLIENTES_id_cliente, VISITAS_id_visita)
        VALUES ('Acumulacion', 'Bono de bienvenida', @BONO_BIENVENIDA, GETDATE(), @id_cliente, NULL);

        IF @tc = 0 COMMIT;
        SET @id_cliente_out = @id_cliente;
        IF @devolver = 1 SELECT @id_cliente AS id_cliente, @id_usuario AS id_usuario;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Clientes_Registrar;
        THROW;
    END CATCH
END
GO
