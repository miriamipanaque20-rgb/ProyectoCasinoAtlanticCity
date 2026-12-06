-- Registra un caso (RF04) con sus adjuntos (RF07) en una sola transaccion.
-- Numero de caso automatico AC-#### desde la secuencia SEQ_NUMERO_CASO.
-- @adjuntos: JSON opcional [{"nombre":"x.pdf","tipo":"PDF","ruta":"<uuid>.pdf"}, ...]
--            Los archivos ya estan guardados por el backend; aqui se registran sus datos.
-- Errores 503xx (caso) y 504xx (adjuntos), ver mensajes abajo.
CREATE OR ALTER PROCEDURE dbo.usp_Incidencias_Registrar
    @id_cliente   INT,
    @tipo         NVARCHAR(20),
    @id_categoria INT,
    @asunto       NVARCHAR(4000),
    @descripcion  NVARCHAR(4000),
    @adjuntos     NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MAX_ADJUNTOS INT = 3;   -- Anexo 6.4
    DECLARE @tc INT = @@TRANCOUNT;
    SET @asunto = NULLIF(LTRIM(RTRIM(@asunto)), '');
    SET @descripcion = NULLIF(LTRIM(RTRIM(@descripcion)), '');
    SET @adjuntos = NULLIF(LTRIM(RTRIM(@adjuntos)), '');

    BEGIN TRY
        IF @tc = 0 BEGIN TRAN; ELSE SAVE TRAN usp_Incidencias_Registrar;

        IF NOT EXISTS (SELECT 1 FROM CLIENTES WHERE id_cliente = @id_cliente)
            THROW 50301, N'Cliente no encontrado', 1;
        IF @tipo IS NULL OR @tipo NOT IN (N'Queja', N'Solicitud', N'Problema')
            THROW 50302, N'Tipo de caso no válido: use Queja, Solicitud o Problema', 1;
        IF NOT EXISTS (SELECT 1 FROM CATEGORIAS_INCIDENCIAS WHERE id_categoria = @id_categoria)
            THROW 50303, N'Categoría no encontrada', 1;
        IF @asunto IS NULL
            THROW 50304, N'El asunto es obligatorio', 1;
        IF LEN(@asunto) > 150
            THROW 50305, N'El asunto admite como máximo 150 caracteres', 1;
        IF @descripcion IS NULL
            THROW 50306, N'La descripción es obligatoria', 1;
        IF LEN(@descripcion) > 500
            THROW 50307, N'La descripción admite como máximo 500 caracteres', 1;

        DECLARE @lista TABLE (nombre NVARCHAR(400), tipo NVARCHAR(20), ruta NVARCHAR(600));
        IF @adjuntos IS NOT NULL
        BEGIN
            IF ISJSON(@adjuntos) = 0
                THROW 50401, N'Formato de adjuntos no válido', 1;
            INSERT INTO @lista (nombre, tipo, ruta)
            SELECT nombre, UPPER(tipo), ruta
            FROM OPENJSON(@adjuntos) WITH (nombre NVARCHAR(400) '$.nombre', tipo NVARCHAR(20) '$.tipo', ruta NVARCHAR(600) '$.ruta');
            IF (SELECT COUNT(*) FROM @lista) > @MAX_ADJUNTOS
                THROW 50402, N'Se admiten como máximo 3 archivos por caso', 1;
            IF EXISTS (SELECT 1 FROM @lista WHERE tipo IS NULL OR tipo NOT IN (N'PDF', N'JPG', N'PNG'))
                THROW 50403, N'Formato de archivo no permitido: solo PDF, JPG o PNG', 1;
            IF EXISTS (SELECT 1 FROM @lista WHERE NULLIF(nombre, N'') IS NULL OR NULLIF(ruta, N'') IS NULL
                                               OR LEN(nombre) > 255 OR LEN(ruta) > 500)
                THROW 50401, N'Formato de adjuntos no válido', 1;
        END

        DECLARE @n BIGINT = NEXT VALUE FOR dbo.SEQ_NUMERO_CASO;
        DECLARE @digitos NVARCHAR(20) = CAST(@n AS NVARCHAR(20));
        DECLARE @numero_caso NVARCHAR(20) =
            N'AC-' + CASE WHEN LEN(@digitos) < 4 THEN RIGHT(N'0000' + @digitos, 4) ELSE @digitos END;
        DECLARE @ahora DATETIME = GETDATE();

        INSERT INTO INCIDENCIAS (numero_caso, tipo, asunto, descripcion, estado, respuesta_solucion, fecha_registro,
                                 fecha_cierre, CATEGORIAS_INCIDENCIAS_id_categoria, CLIENTES_id_cliente, EMPLEADOS_id_empleado)
        VALUES (@numero_caso, @tipo, @asunto, @descripcion, 'Pendiente', NULL, @ahora,
                NULL, @id_categoria, @id_cliente, NULL);
        DECLARE @id_incidencia INT = SCOPE_IDENTITY();

        INSERT INTO HISTORIAL_INCIDENCIAS (INCIDENCIAS_id_incidencia, EMPLEADOS_id_empleado, estado_anterior, estado_nuevo, comentario, fecha_cambio)
        VALUES (@id_incidencia, NULL, NULL, 'Pendiente', 'Caso registrado', @ahora);

        INSERT INTO ADJUNTOS_INCIDENCIA (INCIDENCIAS_id_incidencia, nombre_archivo, tipo_archivo, ruta_url, fecha_carga)
        SELECT @id_incidencia, nombre, tipo, ruta, @ahora FROM @lista;

        IF @tc = 0 COMMIT;
        SELECT @id_incidencia AS id_incidencia, @numero_caso AS numero_caso;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() = -1 OR (@tc = 0 AND XACT_STATE() = 1) ROLLBACK;
        ELSE IF XACT_STATE() = 1 ROLLBACK TRAN usp_Incidencias_Registrar;
        THROW;
    END CATCH
END
GO
