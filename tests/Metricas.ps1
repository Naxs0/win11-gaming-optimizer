<#
  Prueba de las metricas y del veredicto con datos sinteticos conocidos.
  Comprueba que el informe declare mejora SOLO cuando la hay, y "sin diferencia" cuando no.
#>
$ErrorActionPreference = 'Stop'
$src = Join-Path (Split-Path $PSScriptRoot -Parent) 'src'
. (Join-Path $src 'Metricas.ps1')
$fallos = 0
function Afirmar($condicion, $texto) {
    if ($condicion) { Write-Host "OK  $texto" -ForegroundColor Green }
    else { Write-Host "FALLO  $texto" -ForegroundColor Red; $script:fallos++ }
}

# Crea una pasada: frametime base (ms) con ruido +/-ruido y un tiron cada 'cadaTiron' frames
function New-Pasada([string] $dir, [string] $nombre, [double] $base, [double] $ruido, [int] $cadaTiron, [int] $semilla) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $rnd = New-Object System.Random $semilla
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('Application,ProcessID,MsBetweenPresents,MsCPUBusy,MsGPUBusy')
    for ($i = 0; $i -lt 3000; $i++) {
        $ft = $base + ($rnd.NextDouble() * 2 - 1) * $ruido
        if ($cadaTiron -gt 0 -and $i % $cadaTiron -eq 0) { $ft = $base * 4 }
        $l = 'Juego.exe,1,{0},{1},{2}' -f $ft.ToString('F4', $script:Cultura), ($ft * 0.9).ToString('F4', $script:Cultura), ($ft * 0.6).ToString('F4', $script:Cultura)
        [void]$sb.AppendLine($l)
    }
    [IO.File]::WriteAllText((Join-Path $dir "juego-$nombre.csv"), $sb.ToString())
    @{ Proceso = 'Juego.exe'; Lugar = 'Prueba'; Fecha = '2026-01-01T00:00:00' } | ConvertTo-Json |
        Set-Content (Join-Path $dir "juego-$nombre.json")
}

# --- 1. Metricas basicas: 10 ms constantes = 100 FPS
$t = Join-Path $env:TEMP "w11go-metricas-$(Get-Random)"
New-Pasada "$t\unit" 'a' 10 0 0 1
$m = Get-MetricasCaptura (Read-CapturaPresentMon "$t\unit\juego-a.csv" 'Juego.exe')
Afirmar ($m.FpsPromedio -eq 100 -and $m.Low1 -eq 100 -and $m.TironesPct -eq 0) '10 ms constantes = 100 FPS, 1% low 100, 0 tirones'
Afirmar ($m.CargaGpuPct -eq 60 -and $m.CargaCpuPct -eq 90) 'Carga de GPU 60% y CPU 90% (limita la CPU)'

# --- 2. Mejora real: 60 FPS -> 66.7 FPS, con poco ruido
foreach ($s in 1..3) { New-Pasada "$t\mejora\Antes" "a$s" 16.667 0.5 200 $s; New-Pasada "$t\mejora\Despues" "d$s" 15.0 0.5 400 (10 + $s) }
& (Join-Path $src 'Informe.ps1') -Carpeta "$t\mejora" -NoAbrir | Out-Null
$r = Get-Content "$t\mejora\resumen.json" -Raw | ConvertFrom-Json
$fps = $r.comparacion | Where-Object Clave -eq 'FpsPromedio'
Afirmar ($fps.Resultado -eq 'mejora' -and [math]::Abs($fps.DeltaPct - 11.1) -lt 1.5) "Detecta mejora real de ~11% (calculado: $($fps.DeltaPct)%)"
Afirmar ($r.tono -eq 'bueno' -and $r.titular -like 'Mejora medible*') "Veredicto positivo: $($r.titular)"
Afirmar (Test-Path "$t\mejora\informe.html") 'Genera informe.html'

# --- 3. Sin cambio real: mismos datos con ruido -> no debe inventar una mejora
foreach ($s in 1..3) { New-Pasada "$t\igual\Antes" "a$s" 16.667 1.5 200 (20 + $s); New-Pasada "$t\igual\Despues" "d$s" 16.667 1.5 200 (30 + $s) }
& (Join-Path $src 'Informe.ps1') -Carpeta "$t\igual" -NoAbrir | Out-Null
$r = Get-Content "$t\igual\resumen.json" -Raw | ConvertFrom-Json
$fps = $r.comparacion | Where-Object Clave -eq 'FpsPromedio'
Afirmar ($fps.Resultado -eq 'igual' -and $r.tono -eq 'neutro') "Sin cambio real -> 'sin diferencia' (delta $($fps.DeltaPct)%)"

# --- 4. Empeora: debe decirlo
foreach ($s in 1..3) { New-Pasada "$t\peor\Antes" "a$s" 15.0 0.5 0 (40 + $s); New-Pasada "$t\peor\Despues" "d$s" 16.667 0.5 0 (50 + $s) }
& (Join-Path $src 'Informe.ps1') -Carpeta "$t\peor" -NoAbrir | Out-Null
$r = Get-Content "$t\peor\resumen.json" -Raw | ConvertFrom-Json
Afirmar ($r.tono -eq 'malo') "Empeoramiento -> veredicto negativo: $($r.titular)"

Remove-Item $t -Recurse -Force
Write-Host ''
if ($fallos) { Write-Host "$fallos prueba(s) fallaron" -ForegroundColor Red; exit 1 }
Write-Host 'Todas las pruebas de metricas pasaron' -ForegroundColor Green
exit 0
