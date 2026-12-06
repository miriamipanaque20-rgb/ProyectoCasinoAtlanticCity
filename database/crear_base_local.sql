-- =====================================================================
-- crear_base_local.sql  (modo SQLCMD)
-- Crea la base ATLANTIC_CITY en LocalDB con sus archivos en database/data.
--
-- Variables (se leen de variables de entorno con el mismo nombre):
--   DataDir  ruta absoluta de la carpeta database\data (debe existir)
--   Recrear  SI para borrar y recrear la base si ya existe; NO en otro caso
--
-- Lo mas simple es usar database\desplegar_local.ps1, que define las
-- variables y llama a este script.
-- =====================================================================
SET NOCOUNT ON;
GO

IF DB_ID('ATLANTIC_CITY') IS NOT NULL
BEGIN
    IF '$(Recrear)' <> 'SI'
        THROW 50002, 'La base ATLANTIC_CITY ya existe. Use Recrear=SI para borrarla y crearla de nuevo.', 1;

    ALTER DATABASE ATLANTIC_CITY SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ATLANTIC_CITY;
    PRINT 'Base ATLANTIC_CITY anterior eliminada.';
END
GO

CREATE DATABASE ATLANTIC_CITY
    ON PRIMARY (NAME = ATLANTIC_CITY, FILENAME = '$(DataDir)\ATLANTIC_CITY.mdf')
    LOG ON (NAME = ATLANTIC_CITY_log, FILENAME = '$(DataDir)\ATLANTIC_CITY_log.ldf');
GO

PRINT 'Base ATLANTIC_CITY creada en $(DataDir).';
GO
