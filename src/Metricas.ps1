# ============================================================================
#  Calculo de metricas a partir de capturas de PresentMon (CSV).
#  Lo usan Medir.ps1 e Informe.ps1 (se carga con ". .\Metricas.ps1").
# ============================================================================

$script:Cultura = [Globalization.CultureInfo]::InvariantCulture

function ConvertTo-Numero([string] $texto) {
    $n = 0.0
    if ([double]::TryParse($texto, [Globalization.NumberStyles]::Float, $script:Cultura, [ref]$n)) { return $n }
    return $null
}

# Lee una captura y devuelve los tiempos por frame (ms) del proceso indicado.
function Read-CapturaPresentMon([string] $csv, [string] $proceso) {
    $ft = New-Object System.Collections.Generic.List[double]
    $cpu = New-Object System.Collections.Generic.List[double]
    $gpu = New-Object System.Collections.Generic.List[double]
    foreach ($fila in Import-Csv -Path $csv) {
        if ($proceso -and $fila.Application -ne $proceso) { continue }
        $t = ConvertTo-Numero $fila.MsBetweenPresents
        if ($null -eq $t -or $t -le 0 -or $t -gt 5000) { continue }   # descarta pausas (alt-tab, cargas)
        $ft.Add($t)
        $c = ConvertTo-Numero $fila.MsCPUBusy; $cpu.Add($(if ($null -ne $c) { $c } else { [double]::NaN }))
        $g = ConvertTo-Numero $fila.MsGPUBusy; $gpu.Add($(if ($null -ne $g) { $g } else { [double]::NaN }))
    }
    [pscustomobject]@{ Frametimes = $ft.ToArray(); CpuBusy = $cpu.ToArray(); GpuBusy = $gpu.ToArray() }
}

function Get-Percentil([double[]] $ordenados, [double] $p) {
    if (-not $ordenados.Count) { return [double]::NaN }
    $pos = ($ordenados.Count - 1) * $p
    $i = [math]::Floor($pos); $f = $pos - $i
    if ($i + 1 -ge $ordenados.Count) { return $ordenados[$i] }
    return $ordenados[$i] + ($ordenados[$i + 1] - $ordenados[$i]) * $f
}

# FPS promedio, 1% y 0.1% low (por percentil del frametime), tirones y carga de CPU/GPU.
function Get-MetricasCaptura($captura) {
    $ft = $captura.Frametimes
    if ($ft.Count -lt 30) { return $null }
    $ordenados = [double[]]($ft | Sort-Object)
    $suma = 0.0; foreach ($t in $ft) { $suma += $t }
    $media = $suma / $ft.Count
    $mediana = Get-Percentil $ordenados 0.5
    $tirones = 0; foreach ($t in $ft) { if ($t -gt 2 * $mediana -and $t -gt 8) { $tirones++ } }
    $sumaCpu = 0.0; $sumaGpu = 0.0; $sumaFt = 0.0
    for ($i = 0; $i -lt $ft.Count; $i++) {
        if (-not [double]::IsNaN($captura.GpuBusy[$i]) -and -not [double]::IsNaN($captura.CpuBusy[$i])) {
            $sumaGpu += $captura.GpuBusy[$i]; $sumaCpu += $captura.CpuBusy[$i]; $sumaFt += $ft[$i]
        }
    }
    [pscustomobject]@{
        Frames        = $ft.Count
        Segundos      = [math]::Round($suma / 1000, 1)
        FpsPromedio   = [math]::Round(1000 / $media, 1)
        Low1          = [math]::Round(1000 / (Get-Percentil $ordenados 0.99), 1)
        Low01         = [math]::Round(1000 / (Get-Percentil $ordenados 0.999), 1)
        FrametimeMedianoMs = [math]::Round($mediana, 2)
        TironesPct    = [math]::Round(100 * $tirones / $ft.Count, 2)
        CargaGpuPct   = $(if ($sumaFt -gt 0) { [math]::Round([math]::Min(100, 100 * $sumaGpu / $sumaFt), 0) } else { $null })
        CargaCpuPct   = $(if ($sumaFt -gt 0) { [math]::Round([math]::Min(100, 100 * $sumaCpu / $sumaFt), 0) } else { $null })
    }
}

# Serie reducida para graficar: tiempo (s) y frametime (ms), conservando los picos.
function Get-SerieFrametime([double[]] $ft, [int] $maxPuntos = 1200) {
    $paso = [math]::Max(1, [math]::Ceiling($ft.Count / $maxPuntos))
    $t = 0.0; $puntos = New-Object System.Collections.Generic.List[object]
    for ($i = 0; $i -lt $ft.Count; $i += $paso) {
        $max = 0.0; $fin = [math]::Min($ft.Count, $i + $paso)
        for ($j = $i; $j -lt $fin; $j++) { if ($ft[$j] -gt $max) { $max = $ft[$j] }; $t += $ft[$j] }
        $puntos.Add(@([math]::Round($t / 1000, 2), [math]::Round($max, 2)))
    }
    return , $puntos.ToArray()
}

function Get-Media([double[]] $v) { if (-not $v.Count) { return $null }; ($v | Measure-Object -Average).Average }
function Get-Desviacion([double[]] $v) {
    if ($v.Count -lt 2) { return $null }
    $m = Get-Media $v; $s = 0.0; foreach ($x in $v) { $s += ($x - $m) * ($x - $m) }
    [math]::Sqrt($s / ($v.Count - 1))
}
