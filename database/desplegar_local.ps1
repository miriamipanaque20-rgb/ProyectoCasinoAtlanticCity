<#
.SYNOPSIS
    Crea (o recrea) la base ATLANTIC_CITY en SQL Server LocalDB y despliega el modelo completo.

.EXAMPLE
    .\database\desplegar_local.ps1                 # crea la base si no existe
    .\database\desplegar_local.ps1 -Recrear        # borra la base local y la crea de nuevo
    .\database\desplegar_local.ps1 -Recrear -Pruebas   # ademas ejecuta las pruebas de humo
    .\database\desplegar_local.ps1 -Recrear -DatosAnio # ademas carga un ano de operacion simulada
#>
param(
    [switch]$Recrear,
    [switch]$Pruebas,
    [switch]$DatosAnio,
    [string]$Servidor = "(localdb)\MSSQLLocalDB"
)

$ErrorActionPreference = "Stop"
$dbDir = $PSScriptRoot

function Invoke-Sql([string[]]$SqlArgs) {
    & sqlcmd -S $Servidor -b -I -f 65001 @SqlArgs
    if ($LASTEXITCODE -ne 0) { throw "sqlcmd termino con error ($LASTEXITCODE)." }
}

if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) {
    throw "No se encontro sqlcmd. Instale las herramientas de linea de comandos de SQL Server."
}

# Todo procedimiento de stored_procedures/ debe estar listado en desplegar.sql
$listado = Get-Content (Join-Path $dbDir "desplegar.sql") -Raw
$faltantes = Get-ChildItem (Join-Path $dbDir "stored_procedures") -Filter *.sql |
    Where-Object { $listado -notmatch [regex]::Escape("stored_procedures/$($_.Name)") }
if ($faltantes) {
    throw "Estos procedimientos no estan en desplegar.sql: $($faltantes.Name -join ', ')"
}

if ($Servidor -like "(localdb)*") { & sqllocaldb start ($Servidor -replace '^\(localdb\)\\', '') | Out-Null }

$env:DataDir = Join-Path $dbDir "data"
$env:Recrear = if ($Recrear) { "SI" } else { "NO" }
New-Item -ItemType Directory -Force $env:DataDir | Out-Null

Write-Host "== Creando la base en $Servidor"
Invoke-Sql @("-i", (Join-Path $dbDir "crear_base_local.sql"))

Push-Location $dbDir
try {
    Invoke-Sql @("-d", "ATLANTIC_CITY", "-i", "desplegar.sql")
    if ($Pruebas) {
        foreach ($prueba in Get-ChildItem (Join-Path $dbDir "tests") -Filter "smoke_*.sql" | Sort-Object Name) {
            Write-Host "== Pruebas de humo: $($prueba.Name)"
            Invoke-Sql @("-d", "ATLANTIC_CITY", "-W", "-i", "tests/$($prueba.Name)")
        }
    }
    # Va despues de las pruebas de humo: estas esperan solo los datos demo
    if ($DatosAnio) {
        Write-Host "== Datos de un ano de operacion (seeds/datos_un_anio.sql)"
        Invoke-Sql @("-d", "ATLANTIC_CITY", "-W", "-i", "seeds/datos_un_anio.sql")
    }
}
finally {
    Pop-Location
}
Write-Host "Listo."
