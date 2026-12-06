<#
.SYNOPSIS
    Respaldo completo y verificado de la base ATLANTIC_CITY y de los adjuntos de los casos (RNF05).

.DESCRIPTION
    1. BACKUP DATABASE con CHECKSUM a <Destino>\ATLANTIC_CITY_<aaaaMMdd_HHmm>.bak
    2. RESTORE VERIFYONLY del archivo (lee el respaldo completo y comprueba las sumas de verificacion)
    3. Copia comprimida de los adjuntos (backend\storage\adjuntos) con el mismo sello de fecha
    4. Solo si todo lo anterior salio bien: elimina los respaldos con mas de -Retencion dias

    LocalDB no tiene SQL Agent: la ejecucion diaria se registra en el Programador de tareas de Windows con -Programar.

.EXAMPLE
    .\database\respaldar.ps1                      # respalda ahora en database\respaldos
    .\database\respaldar.ps1 -Retencion 30        # conserva 30 dias
    .\database\respaldar.ps1 -Programar           # registra la tarea diaria "AtlanticCity-Respaldo" a las 02:00
    .\database\respaldar.ps1 -Programar -Hora 23:30
    schtasks /Delete /TN AtlanticCity-Respaldo /F # quita la tarea programada
#>
param(
    [string]$Destino = (Join-Path $PSScriptRoot "respaldos"),
    [int]$Retencion = 14,
    [string]$Servidor = "(localdb)\MSSQLLocalDB",
    [string]$Base = "ATLANTIC_CITY",
    [switch]$Programar,
    [string]$Hora = "02:00"
)

$ErrorActionPreference = "Stop"
$raiz = Split-Path $PSScriptRoot -Parent

if ($Programar) {
    $script = $MyInvocation.MyCommand.Path
    $accion = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$script`" -Destino `"$Destino`" -Retencion $Retencion"
    & schtasks /Create /TN "AtlanticCity-Respaldo" /TR $accion /SC DAILY /ST $Hora /F | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "No se pudo registrar la tarea programada." }
    Write-Host "Tarea 'AtlanticCity-Respaldo' registrada: todos los dias a las $Hora."
    Write-Host "Para quitarla: schtasks /Delete /TN AtlanticCity-Respaldo /F"
    return
}

if ($Retencion -lt 1) { throw "La retencion debe ser de al menos 1 dia." }
if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) {
    throw "No se encontro sqlcmd. Instale las herramientas de linea de comandos de SQL Server."
}
if ($Servidor -like "(localdb)*") { & sqllocaldb start ($Servidor -replace '^\(localdb\)\\', '') | Out-Null }

New-Item -ItemType Directory -Force $Destino | Out-Null
$Destino = (Resolve-Path $Destino).Path
$sello = Get-Date -Format "yyyyMMdd_HHmm"
$bak = Join-Path $Destino "$($Base)_$sello.bak"

function Invoke-Sql([string]$Consulta) {
    & sqlcmd -S $Servidor -b -I -f 65001 -Q $Consulta | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "sqlcmd termino con error ($LASTEXITCODE)." }
}

Write-Host "== Respaldo de $Base en $bak"
Invoke-Sql "SET NOCOUNT ON; BACKUP DATABASE [$Base] TO DISK = N'$bak' WITH INIT, CHECKSUM, NAME = N'$Base completo $sello';"

Write-Host "== Verificacion del respaldo"
Invoke-Sql "RESTORE VERIFYONLY FROM DISK = N'$bak' WITH CHECKSUM;"

$adjuntos = Join-Path $raiz "backend\storage\adjuntos"
if ((Test-Path $adjuntos) -and (Get-ChildItem $adjuntos -File -Recurse | Select-Object -First 1)) {
    $zip = Join-Path $Destino "adjuntos_$sello.zip"
    Write-Host "== Adjuntos en $zip"
    Compress-Archive -Path (Join-Path $adjuntos "*") -DestinationPath $zip -Force
    # Verificacion: el ZIP se puede abrir y tiene la misma cantidad de archivos
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archivo = [System.IO.Compression.ZipFile]::OpenRead($zip)
    try { $enZip = ($archivo.Entries | Where-Object { $_.Name }).Count } finally { $archivo.Dispose() }
    $enDisco = (Get-ChildItem $adjuntos -File -Recurse).Count
    if ($enZip -ne $enDisco) { throw "El ZIP de adjuntos tiene $enZip archivos y la carpeta $enDisco." }
} else {
    Write-Host "== Sin adjuntos que respaldar"
}

# Retencion: solo despues de un respaldo verificado
$limite = (Get-Date).AddDays(-$Retencion)
$viejos = Get-ChildItem $Destino -File | Where-Object {
    ($_.Name -like "$($Base)_*.bak" -or $_.Name -like "adjuntos_*.zip") -and $_.LastWriteTime -lt $limite
}
foreach ($v in $viejos) { Remove-Item $v.FullName -Force }

$tamano = [math]::Round((Get-Item $bak).Length / 1MB, 1)
Write-Host "== Respaldo verificado: $bak ($tamano MB). Retencion: $Retencion dias; eliminados: $(@($viejos).Count)."
