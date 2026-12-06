# Base de datos ATLANTIC_CITY

Modelo en SQL Server con tablas y procedimientos almacenados.

## Requisitos

- **SQL Server 2016 SP1 o superior.** Los scripts usan `CREATE OR ALTER`.
- Para desarrollo: **SQL Server LocalDB**. Se instala con
  [SQL Server Express](https://www.microsoft.com/sql-server/sql-server-downloads) (opción "LocalDB") o con Visual Studio.
  Para comprobar que está instalado: `sqllocaldb info`.
- **sqlcmd** (herramientas de línea de comandos de SQL Server) y **ODBC Driver 18 for SQL Server**, que usa el backend.

## Crear la base local

Desde la raíz del proyecto, en PowerShell:

```powershell
.\database\desplegar_local.ps1                    # crea la base si no existe
.\database\desplegar_local.ps1 -Recrear -Pruebas  # la borra, la crea de nuevo y ejecuta las pruebas de humo
.\database\desplegar_local.ps1 -Recrear -DatosAnio  # ademas carga un año de operación simulada (demostraciones)
```

La base queda en `(localdb)\MSSQLLocalDB` con sus archivos en `database/data/`. El repositorio incluye una copia
de esos archivos con los datos de la presentación; para empezar desde cero basta con ejecutar este script.

`-Recrear` borra **solo** la base `ATLANTIC_CITY` local y todos sus datos.

### Sin PowerShell (o en un servidor real)

```bash
cd database
sqlcmd -S "<servidor>" -d ATLANTIC_CITY -b -I -f 65001 -i desplegar.sql
```

La base `ATLANTIC_CITY` debe existir y estar vacía.

## Usuarios de prueba

Todos usan la contraseña de desarrollo **`Demo2026!`**. Solo existe en los datos de prueba: nunca la uses en producción.

| Perfil | Cómo ingresar |
|---|---|
| Administrador | Correo `admin@atlanticcity.pe` |
| Cliente (segmento Oro) | Correo `cliente1@atlanticcity.pe` |
| Cliente (segmento Plata) | Correo `cliente2@atlanticcity.pe` |
| Empleado, Operaciones | Gerencia Operaciones, código `EMP001` |
| Empleado, Servicio al Cliente | Gerencia Servicio al Cliente, código `EMP002` |
| Empleado, Marketing | Gerencia Marketing, código `EMP003` |
| Empleado, Desarrollo de Negocios | Gerencia Desarrollo de Negocios, código `EMP004` |
| Empleado, TI | Gerencia TI, código `EMP005` |

Para generar el hash de otra contraseña: `backend\.venv\Scripts\python backend\scripts\generar_hash.py`.

## Estructura

| Carpeta / archivo | Contenido |
|---|---|
| `schema/001_esquema_base.sql` | Tablas, restricciones y vistas (copia de las líneas 1–719 de `ATLANTIC_CITY_ACTUALIZADO.sql`) |
| `migrations/` | Cambios incrementales numerados. No se modifica una migración ya aplicada |
| `stored_procedures/` | Un archivo por procedimiento: `usp_<Entidad>_<Accion>.sql` |
| `seeds/001_datos_demo.sql` | Datos de demostración (líneas 720–1217 del script original, con hashes reales) |
| `seeds/002_datos_demo_fase2.sql` | Visitas, comprobante, usuario de Marketing y promoción en Borrador para la fase 2 |
| `seeds/003_datos_demo_fase3.sql` | Usuarios de Desarrollo de Negocios y TI para la fase 3 |
| `seeds/generar_datos_un_anio.py`, `seeds/datos_un_anio.sql` | Un año de operación simulada (168 clientes, visitas, consumos, campañas, canjes, avisos y casos) con fechas relativas a hoy. Solo se carga con `-DatosAnio`; las pruebas de humo y de integración esperan los datos demo sin él |
| `seeds/900_sincronizar_secuencias.sql` | Ajusta la secuencia del número de caso después de cargar datos |
| `tests/smoke_fase1.sql`, `tests/smoke_fase2.sql`, `tests/smoke_fase3.sql` | Pruebas de humo de los procedimientos almacenados (se ejecutan con `-Pruebas`) |
| `desplegar.sql` | Ejecuta todo en orden. Al crear un procedimiento, agrégalo aquí |
| `crear_base_local.sql`, `desplegar_local.ps1` | Crean la base local en LocalDB |

El script original `ATLANTIC_CITY_ACTUALIZADO.sql` de la raíz se conserva sin cambios como referencia.
