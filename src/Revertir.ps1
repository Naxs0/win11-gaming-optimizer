<#
.SYNOPSIS
  Deshace los cambios de Optimizar.ps1 usando C:\ProgramData\Win11Gaming\respaldo.json.

.DESCRIPTION
  Restaura servicios, tareas programadas, valores de registro, plan de energia, hibernacion
  y las exclusiones de Defender agregadas por el optimizador.
  Las apps quitadas no se reinstalan solas: se pueden bajar de la Microsoft Store.
  Tambien queda el punto de restauracion "Antes de Win11 Gaming Optimizer".
#>
[CmdletBinding()]
param([switch] $Desatendido)

$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) {
    $a = @('-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"")
    if ($Desatendido) { $a += '-Desatendido' }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $a
    return
}

function Ok($t)    { Write-Host "    [OK] $t" -ForegroundColor Green }
function Aviso($t) { Write-Host "    [!] $t" -ForegroundColor Yellow }
function Salir { if (-not $Desatendido) { Read-Host "`nPresiona Enter para salir" | Out-Null } }

$dirDatos = Join-Path $env:ProgramData 'Win11Gaming'
$archivo  = Join-Path $dirDatos 'respaldo.json'
if (-not (Test-Path $archivo)) {
    Write-Host "No hay respaldo en $archivo (no se ha optimizado, o ya se revirtio)." -ForegroundColor Yellow
    Write-Host 'Si necesitas volver atras igual, usa un punto de restauracion del sistema.'
    Salir; return
}
$r = Get-Content $archivo -Raw | ConvertFrom-Json
Write-Host "Restaurando la configuracion del $($r.Fecha)..." -ForegroundColor Cyan

foreach ($s in @($r.Servicios)) {
    if (-not $s) { continue }
    $ruta = "HKLM:\SYSTEM\CurrentControlSet\Services\$($s.Nombre)"
    if (Test-Path $ruta) {
        Set-ItemProperty -Path $ruta -Name Start -Value ([int]$s.Start) -Type DWord -ErrorAction SilentlyContinue
        Ok "Servicio $($s.Nombre) restaurado"
    }
}

foreach ($t in @($r.Tareas)) {
    if ($t -and $t.Estado -ne 'Disabled') {
        Enable-ScheduledTask -TaskPath $t.Ruta -TaskName $t.Nombre -ErrorAction SilentlyContinue | Out-Null
        Ok "Tarea $($t.Nombre) reactivada"
    }
}

$n = 0
foreach ($v in @($r.Registro)) {
    if (-not $v) { continue }
    try {
        if ($v.Existia) {
            if (-not (Test-Path $v.Ruta)) { New-Item -Path $v.Ruta -Force | Out-Null }
            $valor = $v.Valor
            if ($v.Tipo -eq 'DWord') { $valor = [int]$valor }
            New-ItemProperty -Path $v.Ruta -Name $v.Nombre -PropertyType $v.Tipo -Value $valor -Force -ErrorAction Stop | Out-Null
        } elseif (Test-Path $v.Ruta) {
            Remove-ItemProperty -Path $v.Ruta -Name $v.Nombre -ErrorAction SilentlyContinue
        }
        $n++
    } catch { Aviso "No se pudo restaurar $($v.Ruta)\$($v.Nombre)" }
}
Ok "$n valores de registro restaurados"

# Se extrae solo el GUID (respaldos antiguos guardaban la linea completa de powercfg, en el idioma de Windows)
$guidRegex = '[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}'
$planOriginal = [regex]::Match("$($r.PlanEnergia)", $guidRegex).Value
if (-not $planOriginal) { $planOriginal = '381b4222-f694-41f0-9685-ff5bb260df2e' }   # Equilibrado
powercfg /setactive $planOriginal
if ($LASTEXITCODE -eq 0) { Ok 'Plan de energia original restaurado' }
else { powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e; Aviso 'Se activo el plan "Equilibrado"' }
# Borrar el plan creado por el optimizador (si no es el original)
powercfg /list | Select-String -Pattern "($guidRegex)\s+\(Win11 Gaming" | ForEach-Object {
    $g = $_.Matches[0].Groups[1].Value
    if ($g -ne $planOriginal) { powercfg /delete $g | Out-Null }
}
if ($r.Hibernacion -eq 1) { powercfg /hibernate on | Out-Null; Ok 'Hibernacion e inicio rapido reactivados' }

if ($r.PSObject.Properties.Name -contains 'Paginacion' -and $r.Paginacion) {
    . (Join-Path $PSScriptRoot 'Paginacion.ps1')
    $original = [pscustomobject]@{ Automatica = [bool]$r.Paginacion.Automatica; Archivos = @($r.Paginacion.Archivos) }
    if (-not (Test-MismaPaginacion $original (Get-EstadoPaginacion))) {
        try {
            Set-ConfigPaginacion $original
            Ok ("Archivo de paginacion restaurado: {0} (al reiniciar)" -f (Format-EstadoPaginacion $original))
        } catch { Aviso "No se pudo restaurar la paginacion: $($_.Exception.Message)" }
    }
}

$archExcl = Join-Path $dirDatos 'exclusiones.txt'
if (Test-Path $archExcl) {
    foreach ($e in Get-Content $archExcl) {
        if ($e) { Remove-MpPreference -ExclusionPath $e -ErrorAction SilentlyContinue; Ok "Exclusion de Defender quitada: $e" }
    }
    Remove-Item $archExcl -Force
}

Remove-Item $archivo -Force
Write-Host "`nListo. Reinicia el PC. Las apps quitadas se pueden reinstalar desde la Microsoft Store." -ForegroundColor Green
Salir
