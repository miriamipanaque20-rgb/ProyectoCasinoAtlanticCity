<#
.SYNOPSIS
    Prueba de restauracion (RNF05): restaura un respaldo en una base de verificacion aparte, compara la cantidad de
    filas de las tablas principales con la base original y elimina la base de verificacion.

.DESCRIPTION
    Nunca toca la base ATLANTIC_CITY: restaura en ATLANTIC_CITY_VERIFICACION con sus archivos en database\data y la
    elimina al terminar, salga bien o mal. Termina con error si algun conteo no coincide.
    Los conteos se comparan con la base original en el momento de la prueba: si hubo movimientos despues del
    respaldo, pueden diferir; por eso conviene ejecutarla justo despues de respaldar.

.EXAMPLE
    .\database\probar_restauracion.ps1                                   # usa el respaldo mas reciente
    .\database\probar_restauracion.ps1 -Archivo .\database\respaldos\ATLANTIC_CITY_20261119_0200.bak
#>
param(
    [string]$Archivo,
    [string]$Carpeta = (Join-Path $PSScriptRoot "respaldos"),
    [string]$Servidor = "(localdb)\MSSQLLocalDB",
    [string]$Base = "ATLANTIC_CITY"
)

$ErrorActionPreference = "Stop"
$verificacion = "$($Base)_VERIFICACION"
$tablas = @("CLIENTES", "USUARIOS", "VISITAS", "COMPROBANTES", "MOVIMIENTOS_PUNTOS", "PROMOCIONES",
            "CANJES_PROMOCIONES", "INCIDENCIAS", "HISTORIAL_INCIDENCIAS", "NOTIFICACIONES", "AUDITORIA")

if (-not $Archivo) {
    $ultimo = Get-ChildItem $Carpeta -Filter "$($Base)_*.bak" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $ultimo) { throw "No hay respaldos en $Carpeta. Ejecute primero .\database\respaldar.ps1" }
    $Archivo = $ultimo.FullName
}
$Archivo = (Resolve-Path $Archivo).Path
if ($Servidor -like "(localdb)*") { & sqllocaldb start ($Servidor -replace '^\(localdb\)\\', '') | Out-Null }

function Invoke-Sql([string]$Consulta, [switch]$Valor) {
    $salida = & sqlcmd -S $Servidor -b -I -f 65001 -h -1 -W -Q "SET NOCOUNT ON; $Consulta"
    if ($LASTEXITCODE -ne 0) { throw "sqlcmd termino con error ($LASTEXITCODE): $salida" }
    if ($Valor) { return ($salida | Where-Object { $_.Trim() } | Select-Object -Last 1).Trim() }
}

$datos = Join-Path $PSScriptRoot "data"
New-Item -ItemType Directory -Force $datos | Out-Null
$mdf = Join-Path $datos "$verificacion.mdf"
$ldf = Join-Path $datos "$($verificacion)_log.ldf"

Write-Host "== Restaurando $Archivo en $verificacion"
try {
    Invoke-Sql ("RESTORE DATABASE [$verificacion] FROM DISK = N'$Archivo' WITH CHECKSUM, REPLACE, " +
                "MOVE N'$Base' TO N'$mdf', MOVE N'$($Base)_log' TO N'$ldf';")

    $diferencias = 0
    Write-Host ("{0,-24} {1,12} {2,12}" -f "Tabla", "Original", "Restaurada")
    foreach ($t in $tablas) {
        $original = Invoke-Sql "SELECT COUNT(*) FROM [$Base].dbo.[$t];" -Valor
        $restaurada = Invoke-Sql "SELECT COUNT(*) FROM [$verificacion].dbo.[$t];" -Valor
        $marca = if ($original -eq $restaurada) { "" } else { $diferencias++; "  <- distinto" }
        Write-Host ("{0,-24} {1,12} {2,12}{3}" -f $t, $original, $restaurada, $marca)
    }
    $procedimientos = Invoke-Sql "SELECT COUNT(*) FROM [$verificacion].sys.procedures;" -Valor
    Write-Host "Procedimientos almacenados en la copia: $procedimientos"
    if ($diferencias -gt 0) { throw "La restauracion no coincide en $diferencias tabla(s)." }
    Write-Host "== Restauracion verificada: todas las tablas coinciden."
}
finally {
    # Solo se elimina la base de verificacion que creo esta prueba
    & sqlcmd -S $Servidor -b -I -Q "IF DB_ID(N'$verificacion') IS NOT NULL BEGIN ALTER DATABASE [$verificacion] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [$verificacion]; END" | Out-Null
    Write-Host "== Base de verificacion $verificacion eliminada."
}
