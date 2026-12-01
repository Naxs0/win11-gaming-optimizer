<#
.SYNOPSIS
  Genera el informe ANTES vs DESPUES (HTML) con un veredicto calculado a partir de los datos.

.DESCRIPTION
  Lee las mediciones de la carpeta "mediciones" (Antes\ y Despues\), promedia las pasadas,
  calcula la variacion normal entre pasadas y solo declara una mejora (o un empeoramiento)
  si la diferencia es mayor que esa variacion. El veredicto nunca se escribe a mano.
#>
[CmdletBinding()]
param(
    [string] $Carpeta = '',
    [switch] $NoAbrir
)

$ErrorActionPreference = 'Stop'
$raiz = Split-Path $PSScriptRoot -Parent
if (-not $Carpeta) { $Carpeta = Join-Path $raiz 'mediciones' }
. (Join-Path $PSScriptRoot 'Metricas.ps1')

function Read-Estado([string] $estado) {
    $dir = Join-Path $Carpeta $estado
    $pasadas = @()
    foreach ($csv in Get-ChildItem $dir -Filter 'juego-*.csv' -ErrorAction SilentlyContinue | Sort-Object Name) {
        $metaRuta = $csv.FullName -replace '\.csv$', '.json'
        $meta = if (Test-Path $metaRuta) { Get-Content $metaRuta -Raw | ConvertFrom-Json } else { $null }
        $proc = if ($meta.Proceso) { $meta.Proceso } else { '' }
        $cap = Read-CapturaPresentMon $csv.FullName $proc
        $m = Get-MetricasCaptura $cap
        if (-not $m) { continue }
        $pasadas += [pscustomobject]@{
            Archivo = $csv.Name; Fecha = $meta.Fecha; Lugar = $meta.Lugar; Proceso = $proc
            Metricas = $m; Serie = (Get-SerieFrametime $cap.Frametimes)
        }
    }
    $sistemas = @(Get-ChildItem $dir -Filter 'sistema-*.json' -ErrorAction SilentlyContinue |
        ForEach-Object { Get-Content $_.FullName -Raw | ConvertFrom-Json })
    [pscustomobject]@{ Pasadas = $pasadas; Sistemas = $sistemas }
}

function Resumir($pasadas, [string] $campo) {
    $v = [double[]]@($pasadas | ForEach-Object { $_.Metricas.$campo } | Where-Object { $null -ne $_ })
    if (-not $v.Count) { return $null }
    $media = Get-Media $v; $sd = Get-Desviacion $v
    [pscustomobject]@{ Media = [math]::Round($media, 2); Desv = $(if ($null -ne $sd) { [math]::Round($sd, 2) } else { $null })
        CV = $(if ($null -ne $sd -and $media) { [math]::Round(100 * $sd / $media, 2) } else { $null }); N = $v.Count }
}
function Resumir-Sistema($sistemas, [string] $campo) {
    $v = [double[]]@($sistemas | ForEach-Object { $_.$campo } | Where-Object { $null -ne $_ })
    if (-not $v.Count) { return $null }
    return [math]::Round((Get-Media $v), 2)
}

$antes = Read-Estado 'Antes'
$despues = Read-Estado 'Despues'
if (-not ($antes.Pasadas.Count + $despues.Pasadas.Count + $antes.Sistemas.Count + $despues.Sistemas.Count)) {
    Write-Host "No hay mediciones en $Carpeta. Usa Medir.cmd primero." -ForegroundColor Yellow
    return
}

# ---------------------------------------------------------------- comparacion de juego
$campos = [ordered]@{
    FpsPromedio = @{ Nombre = 'FPS promedio'; MasEsMejor = $true;  Unidad = 'FPS' }
    Low1        = @{ Nombre = '1% low';       MasEsMejor = $true;  Unidad = 'FPS' }
    Low01       = @{ Nombre = '0.1% low';     MasEsMejor = $true;  Unidad = 'FPS' }
    TironesPct  = @{ Nombre = 'Tirones';      MasEsMejor = $false; Unidad = '% de frames' }
}
$hayJuego = $antes.Pasadas.Count -and $despues.Pasadas.Count
$nMin = [math]::Min($antes.Pasadas.Count, $despues.Pasadas.Count)
$comparacion = @()
foreach ($k in $campos.Keys) {
    $a = Resumir $antes.Pasadas $k; $d = Resumir $despues.Pasadas $k
    $fila = [ordered]@{ Clave = $k; Nombre = $campos[$k].Nombre; Unidad = $campos[$k].Unidad
        Antes = $a; Despues = $d; DeltaPct = $null; Umbral = $null; Resultado = 'sin datos' }
    if ($a -and $d) {
        # Umbral = variacion normal entre pasadas (2 desviaciones), minimo 2%.
        # Con una sola pasada por estado no se puede medir la variacion: se exige 5%.
        $cvs = @($a.CV, $d.CV) | Where-Object { $null -ne $_ }
        $umbral = if ($cvs.Count -eq 2) { [math]::Max(2, 2 * ($cvs | Measure-Object -Maximum).Maximum) } else { 5 }
        if ($k -eq 'TironesPct') {
            # Para tirones (valores cercanos a 0) se compara en puntos porcentuales
            $delta = $d.Media - $a.Media
            $umbralAbs = if ($null -ne $a.Desv -and $null -ne $d.Desv) { [math]::Max(0.2, 2 * [math]::Max($a.Desv, $d.Desv)) } else { 0.5 }
            $fila.DeltaPct = [math]::Round($delta, 2); $fila.Umbral = [math]::Round($umbralAbs, 2)
            $fila.Resultado = if ($delta -lt -$umbralAbs) { 'mejora' } elseif ($delta -gt $umbralAbs) { 'empeora' } else { 'igual' }
        } elseif ($a.Media -gt 0) {
            $delta = 100 * ($d.Media - $a.Media) / $a.Media
            $fila.DeltaPct = [math]::Round($delta, 1); $fila.Umbral = [math]::Round($umbral, 1)
            $fila.Resultado = if ($delta -gt $umbral) { 'mejora' } elseif ($delta -lt -$umbral) { 'empeora' } else { 'igual' }
        }
    }
    $comparacion += [pscustomobject]$fila
}

# ---------------------------------------------------------------- comparacion de sistema
$camposSis = [ordered]@{
    RamUsadaGB   = @{ Nombre = 'RAM usada en reposo'; Unidad = 'GB'; Decimales = 2 }
    Procesos     = @{ Nombre = 'Procesos';            Unidad = '';   Decimales = 0 }
    Servicios    = @{ Nombre = 'Servicios en ejecución'; Unidad = ''; Decimales = 0 }
    CpuReposoPct = @{ Nombre = 'CPU en reposo';       Unidad = '%';  Decimales = 1 }
}
$sistema = @()
foreach ($k in $camposSis.Keys) {
    $a = Resumir-Sistema $antes.Sistemas $k; $d = Resumir-Sistema $despues.Sistemas $k
    $sistema += [pscustomobject]@{ Clave = $k; Nombre = $camposSis[$k].Nombre; Unidad = $camposSis[$k].Unidad
        Antes = $a; Despues = $d; Delta = $(if ($null -ne $a -and $null -ne $d) { [math]::Round($d - $a, $camposSis[$k].Decimales) } else { $null }) }
}

# ---------------------------------------------------------------- veredicto (calculado)
function Formato-Pct($v) { if ($v -ge 0) { '+{0}%' -f $v } else { '{0}%' -f $v } }
$titular = ''; $tono = 'neutro'; $detalles = @()
$fps = $comparacion | Where-Object Clave -eq 'FpsPromedio'
$low = $comparacion | Where-Object Clave -eq 'Low1'
$low01 = $comparacion | Where-Object Clave -eq 'Low01'
$tir = $comparacion | Where-Object Clave -eq 'TironesPct'
if ($hayJuego) {
    $mejoras = @($fps, $low, $low01 | Where-Object Resultado -eq 'mejora')
    $peores  = @($fps, $low, $low01 | Where-Object Resultado -eq 'empeora')
    if ($mejoras.Count -and -not $peores.Count) {
        $tono = 'bueno'
        $titular = 'Mejora medible: ' + (($mejoras | ForEach-Object { "$(Formato-Pct $_.DeltaPct) en $($_.Nombre)" }) -join ', ')
    } elseif ($peores.Count -and -not $mejoras.Count) {
        $tono = 'malo'
        $titular = 'Rendimiento menor después de optimizar: ' + (($peores | ForEach-Object { "$(Formato-Pct $_.DeltaPct) en $($_.Nombre)" }) -join ', ')
    } elseif ($mejoras.Count -and $peores.Count) {
        $titular = 'Resultado mixto: ' + ((@($mejoras) + @($peores) | ForEach-Object { "$(Formato-Pct $_.DeltaPct) en $($_.Nombre)" }) -join ', ')
    } else {
        $titular = "Sin diferencia significativa en FPS (la variación normal entre pasadas es de ±$($fps.Umbral)%)"
    }
    if ($tir.Resultado -eq 'mejora') { $detalles += ("Menos tirones: {0}% → {1}% de los frames" -f $tir.Antes.Media, $tir.Despues.Media) }
    elseif ($tir.Resultado -eq 'empeora') { $detalles += ("Más tirones: {0}% → {1}% de los frames" -f $tir.Antes.Media, $tir.Despues.Media) }
    if ($fps.Umbral -gt 10) { $detalles += "Las pasadas variaron mucho entre sí (±$($fps.Umbral)%): mide en un lugar más estable (hangar o espacio) para poder detectar diferencias." }
    # Comparar en lugares distintos invalida la comparacion: se avisa
    $norm = { param($p) @($p | ForEach-Object { "$($_.Lugar)".Trim().ToLower() } | Where-Object { $_ } | Sort-Object -Unique) }
    $lugA = & $norm $antes.Pasadas; $lugD = & $norm $despues.Pasadas
    if ($lugA.Count -and $lugD.Count -and (Compare-Object $lugA $lugD)) {
        $detalles += "Los lugares no coinciden (antes: $($lugA -join ', '); después: $($lugD -join ', ')). En juegos como Star Citizen cada lugar rinde distinto, así que esta comparación es poco fiable: mide antes y después en el mismo punto exacto."
    }
    if ($nMin -lt 3) { $detalles += "Confianza baja: solo $nMin pasada(s) por estado. Se recomiendan 3 o más." }
}
$ramS = $sistema | Where-Object Clave -eq 'RamUsadaGB'
$proS = $sistema | Where-Object Clave -eq 'Procesos'
$svcS = $sistema | Where-Object Clave -eq 'Servicios'
if ($null -ne $ramS.Delta) {
    $txt = "En reposo: {0} GB de RAM, {1} procesos, {2} servicios" -f $(if ($ramS.Delta -le 0) { $ramS.Delta } else { "+$($ramS.Delta)" }),
        $(if ($proS.Delta -le 0) { $proS.Delta } else { "+$($proS.Delta)" }), $(if ($svcS.Delta -le 0) { $svcS.Delta } else { "+$($svcS.Delta)" })
    if (-not $titular) { $titular = $txt; if ($ramS.Delta -lt 0) { $tono = 'bueno' } } else { $detalles += $txt }
}
if (-not $titular) { $titular = 'Faltan mediciones: se necesitan datos de ANTES y de DESPUÉS para comparar.' }

$cargaGpu = Resumir $despues.Pasadas 'CargaGpuPct'
if (-not $cargaGpu) { $cargaGpu = Resumir $antes.Pasadas 'CargaGpuPct' }
$limite = $null
$cargaCpu = Resumir $despues.Pasadas 'CargaCpuPct'
if (-not $cargaCpu) { $cargaCpu = Resumir $antes.Pasadas 'CargaCpuPct' }
if ($cargaGpu) {
    $g = [math]::Round($cargaGpu.Media); $c = if ($cargaCpu) { [math]::Round($cargaCpu.Media) } else { $null }
    $limite = if ($g -ge 85) { "La GPU estuvo ocupada ~$g% de cada frame: el límite es la GPU." }
              elseif ($null -ne $c) { "La CPU estuvo ocupada preparando cada frame ~$c% del tiempo y la GPU solo ~$($g)%: el límite es la CPU (la gráfica espera al procesador)." }
              else { "La GPU estuvo ocupada solo ~$g% de cada frame: el límite es la CPU (la gráfica espera al procesador)." }
}

# ---------------------------------------------------------------- equipo
$cs = Get-CimInstance Win32_ComputerSystem
$os = Get-CimInstance Win32_OperatingSystem
$equipo = [ordered]@{
    CPU = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()
    GPU = ((Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic|Remote|Virtual' } | ForEach-Object Name) -join ', ')
    RAM = "{0} GB" -f [math]::Round($cs.TotalPhysicalMemory / 1GB)
    Windows = "$($os.Caption) (build $($os.BuildNumber))"
}
$lugares = @(@($antes.Pasadas) + @($despues.Pasadas) | ForEach-Object Lugar | Where-Object { $_ } | Select-Object -Unique)
$juego = @(@($antes.Pasadas) + @($despues.Pasadas) | ForEach-Object Proceso | Where-Object { $_ } | Select-Object -Unique)

function Pasadas-Json($p) {
    @($p | ForEach-Object { [ordered]@{ archivo = $_.Archivo; fecha = $_.Fecha; lugar = $_.Lugar; m = $_.Metricas } })
}
# Serie representativa: la pasada con el FPS promedio mas cercano a la media del estado
function Serie-Representativa($p) {
    if (-not $p.Count) { return @() }
    $media = (Resumir $p 'FpsPromedio').Media
    ($p | Sort-Object { [math]::Abs($_.Metricas.FpsPromedio - $media) } | Select-Object -First 1).Serie
}

$datos = [ordered]@{
    generado = (Get-Date).ToString('s'); version = '1.2.0'
    titular = $titular; tono = $tono; detalles = $detalles; limite = $limite
    equipo = $equipo; lugares = $lugares; juego = $juego
    pasadasAntes = $antes.Pasadas.Count; pasadasDespues = $despues.Pasadas.Count
    comparacion = $comparacion; sistema = $sistema
    listaAntes = (Pasadas-Json $antes.Pasadas); listaDespues = (Pasadas-Json $despues.Pasadas)
    serieAntes = (Serie-Representativa $antes.Pasadas); serieDespues = (Serie-Representativa $despues.Pasadas)
}
$json = $datos | ConvertTo-Json -Depth 8 -Compress
$plantilla = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'informe-plantilla.html'), [Text.Encoding]::UTF8)
$html = $plantilla.Replace('/*__DATOS__*/null', $json)
$salida = Join-Path $Carpeta 'informe.html'
[IO.File]::WriteAllText($salida, $html, (New-Object Text.UTF8Encoding($false)))
$datos | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $Carpeta 'resumen.json') -Encoding UTF8

Write-Host "`nVEREDICTO: $titular" -ForegroundColor $(switch ($tono) { 'bueno' { 'Green' } 'malo' { 'Red' } default { 'Yellow' } })
$detalles | ForEach-Object { Write-Host "  - $_" }
if ($limite) { Write-Host "  - $limite" }
Write-Host "`nInforme: $salida" -ForegroundColor Cyan
if (-not $NoAbrir) { Start-Process $salida }
