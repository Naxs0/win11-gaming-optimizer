<#
.SYNOPSIS
  Mide el rendimiento ANTES y DESPUES de optimizar, para comparar con datos reales.

.DESCRIPTION
  Dos tipos de medicion:
   - Sistema en reposo: RAM usada, procesos, servicios y uso de CPU sin juegos abiertos.
   - Juego: graba cada frame con PresentMon (herramienta oficial y gratuita de Intel)
     durante N segundos: FPS promedio, 1% low, 0.1% low, tirones y carga de CPU/GPU.
  Los resultados quedan en la carpeta "mediciones". Informe.ps1 genera la comparativa.

.EXAMPLE
  .\Medir.ps1                       # menu interactivo
.EXAMPLE
  .\Medir.ps1 -Estado Antes -Tipo Juego -Lugar 'Hangar Area18'
#>
[CmdletBinding()]
param(
    [ValidateSet('', 'Antes', 'Despues')] [string] $Estado = '',
    [ValidateSet('', 'Juego', 'Sistema')] [string] $Tipo = '',
    [ValidateRange(10, 600)] [int] $Segundos = 60,
    [string] $Proceso = 'StarCitizen.exe',
    [string] $Lugar = '',
    [string] $Carpeta = '',
    [switch] $Desatendido
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$raiz = Split-Path $PSScriptRoot -Parent
if (-not $Carpeta) { $Carpeta = Join-Path $raiz 'mediciones' }

# ---------------------------------------------------------------- elevar (PresentMon lo necesita)
$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $esAdmin) {
    $partes = @("& '$($PSCommandPath -replace "'", "''")'")
    foreach ($k in $PSBoundParameters.Keys) {
        $v = $PSBoundParameters[$k]
        if ($v -is [switch]) { if ($v.IsPresent) { $partes += "-$k" } }
        else { $partes += "-$k '" + ("$v" -replace "'", "''") + "'" }
    }
    $cod = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($partes -join ' '))
    Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $cod
    return
}

. (Join-Path $PSScriptRoot 'Metricas.ps1')
function Ok($t)    { Write-Host "    [OK] $t" -ForegroundColor Green }
function Aviso($t) { Write-Host "    [!] $t" -ForegroundColor Yellow }
function Titulo($t) { Write-Host "`n==> $t" -ForegroundColor Cyan }
function Pausa { if (-not $Desatendido) { Read-Host "`nPresiona Enter para salir" | Out-Null } }

# ---------------------------------------------------------------- PresentMon
function Test-FirmaIntel([string] $ruta) {
    $s = Get-AuthenticodeSignature $ruta
    return ($s.Status -eq 'Valid' -and $s.SignerCertificate.Subject -like '*O=Intel Corporation*')
}
function Get-PresentMon {
    $dir = Join-Path $raiz 'herramientas'
    $exe = Join-Path $dir 'PresentMon.exe'
    if (Test-Path $exe) {
        if (Test-FirmaIntel $exe) { return $exe }
        Remove-Item $exe -Force
        Aviso 'PresentMon.exe no tenia una firma valida de Intel y se borro.'
    }
    Write-Host @'

Para medir FPS se usa PresentMon, la herramienta oficial, gratuita y de codigo abierto de Intel
(https://github.com/GameTechDev/PresentMon). Pesa ~1 MB y se guarda en la carpeta "herramientas".
Despues de descargarla se comprueba que este firmada digitalmente por Intel.
'@
    if ($Desatendido) { throw 'Falta herramientas\PresentMon.exe' }
    if ((Read-Host 'Descargarla ahora? (S/N)') -notmatch '^[sSyY]') { throw 'Sin PresentMon no se puede medir el juego.' }
    $rel = Invoke-RestMethod -UseBasicParsing 'https://api.github.com/repos/GameTechDev/PresentMon/releases/latest'
    $asset = $rel.assets | Where-Object { $_.name -match '^PresentMon-[\d.]+-x64\.exe$' } | Select-Object -First 1
    if (-not $asset) { throw 'No se encontro el ejecutable en la ultima version de PresentMon.' }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile $exe
    if (-not (Test-FirmaIntel $exe)) { Remove-Item $exe -Force; throw 'La descarga no tiene una firma valida de Intel: se borro.' }
    Ok "PresentMon $($rel.tag_name) descargado y verificado (firmado por Intel)"
    return $exe
}

# ---------------------------------------------------------------- menu
Write-Host 'Win11 Gaming Optimizer - Medicion de rendimiento' -ForegroundColor White
$optimizado = Test-Path (Join-Path $env:ProgramData 'Win11Gaming\respaldo.json')
if (-not $Tipo) {
    Write-Host @'

  Que quieres medir?
   1) El sistema en reposo: RAM, procesos y CPU, sin juegos abiertos (30 s)
   2) Una pasada del juego: cada frame durante 60 s mientras juegas
   3) Ver el informe antes/despues
'@
    switch ((Read-Host '  Opcion').Trim()) {
        '1' { $Tipo = 'Sistema' }
        '2' { $Tipo = 'Juego' }
        '3' { & (Join-Path $PSScriptRoot 'Informe.ps1') -Carpeta $Carpeta; return }
        default { Aviso 'Opcion no valida'; Pausa; return }
    }
}
if (-not $Estado) {
    $sugerido = if ($optimizado) { 'D' } else { 'A' }
    Write-Host ("`n  Esta medicion es de ANTES o DESPUES de optimizar? (ahora el PC {0} optimizado)" -f $(if ($optimizado) { 'SI esta' } else { 'NO esta' }))
    $r = (Read-Host "  A = antes, D = despues [Enter = $sugerido]").Trim().ToUpper()
    if (-not $r) { $r = $sugerido }
    $Estado = if ($r -eq 'D') { 'Despues' } else { 'Antes' }
}
if ($Estado -eq 'Antes' -and $optimizado) { Aviso 'El PC esta optimizado: para medir el ANTES primero usa Revertir.cmd y reinicia.' }
if ($Estado -eq 'Despues' -and -not $optimizado) { Aviso 'El PC no esta optimizado: para medir el DESPUES primero usa Optimizar.cmd y reinicia.' }

$dirEstado = Join-Path $Carpeta $Estado
New-Item -ItemType Directory -Force -Path $dirEstado | Out-Null
$sello = Get-Date -Format 'yyyyMMdd-HHmmss'

# ================================================================ SISTEMA EN REPOSO
if ($Tipo -eq 'Sistema') {
    Titulo "Sistema en reposo ($Estado)"
    $arranque = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
    $minutos = [math]::Round(((Get-Date) - $arranque).TotalMinutes)
    Write-Host '  Para que sea justo: cierra todos los programas (navegador, Discord, launcher...)'
    Write-Host '  y mide unos 3-5 minutos despues de encender el PC. No toques nada durante 30 s.'
    if ($minutos -lt 3) { Aviso "El PC se encendio hace $minutos min: espera un poco, Windows aun esta cargando cosas." }
    if (-not $Desatendido) { Read-Host '  Enter para empezar' | Out-Null }
    $cpu = @(); $ram = @()
    for ($i = 1; $i -le 30; $i++) {
        Write-Progress -Activity 'Midiendo sistema en reposo' -PercentComplete ($i * 100 / 30)
        $cpu += (Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime
        $os = Get-CimInstance Win32_OperatingSystem
        $ram += ($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB
        Start-Sleep -Seconds 1
    }
    Write-Progress -Activity 'Midiendo sistema en reposo' -Completed
    $res = [pscustomobject]@{
        Tipo = 'Sistema'; Estado = $Estado; Fecha = (Get-Date).ToString('s'); MinutosEncendido = $minutos
        RamUsadaGB = [math]::Round((Get-Media ([double[]]$ram)), 2)
        CpuReposoPct = [math]::Round((Get-Media ([double[]]$cpu)), 1)
        Procesos = (Get-Process).Count
        Servicios = (Get-Service | Where-Object Status -eq 'Running').Count
        Optimizado = $optimizado
    }
    $res | ConvertTo-Json | Set-Content -Path (Join-Path $dirEstado "sistema-$sello.json") -Encoding UTF8
    Ok ("RAM usada: {0} GB  |  CPU en reposo: {1}%  |  Procesos: {2}  |  Servicios: {3}" -f $res.RamUsadaGB, $res.CpuReposoPct, $res.Procesos, $res.Servicios)
    Ok "Guardado en $dirEstado"
    Pausa; return
}

# ================================================================ JUEGO
$pm = Get-PresentMon
$nombreProc = [IO.Path]::GetFileNameWithoutExtension($Proceso)
$previas = @(Get-ChildItem $dirEstado -Filter 'juego-*.csv' -ErrorAction SilentlyContinue).Count
Titulo ("Pasada {0} del juego ({1}) - {2}" -f ($previas + 1), $Estado, $Proceso)
Write-Host @"
  Para que la comparacion sea justa:
   - Mide SIEMPRE en el mismo lugar y haciendo lo mismo (ej. en el hangar, mirando la nave,
     o en el espacio quieto). En ciudades los FPS dependen del servidor y varian mucho.
   - Misma configuracion grafica y resolucion en ANTES y DESPUES.
   - Haz 3 pasadas de cada estado: el informe las promedia y calcula la variacion normal.
"@
if (-not $Lugar -and -not $Desatendido) { $Lugar = (Read-Host '  Donde vas a medir? (ej. Hangar Area18)').Trim() }

while (-not (Get-Process -Name $nombreProc -ErrorAction SilentlyContinue)) {
    if ($Desatendido) { throw "$Proceso no esta abierto" }
    Aviso "$Proceso no esta abierto. Abre el juego y ve al lugar de la prueba."
    Read-Host '  Enter cuando el juego este abierto' | Out-Null
}
if (-not $Desatendido) {
    Read-Host "  Enter y vuelve al juego: la medicion empieza en 10 s y dura $Segundos s" | Out-Null
    for ($i = 10; $i -ge 1; $i--) { Write-Host "`r  Empieza en $i s...  " -NoNewline; Start-Sleep -Seconds 1 }
    Write-Host ''
}
try { [console]::Beep(880, 250) } catch { }
$csv = Join-Path $dirEstado "juego-$sello.csv"
Write-Host "  Grabando $Segundos s... (sonara un pitido al terminar)" -ForegroundColor Magenta
& $pm --process_name $Proceso --output_file $csv --timed $Segundos --terminate_after_timed `
      --stop_existing_session --session_name W11GamingMedir --no_console_stats 2>&1 | Out-Null
try { [console]::Beep(660, 400) } catch { }

if (-not (Test-Path $csv)) { throw 'PresentMon no genero datos (el juego estaba minimizado o cerrado?).' }
$m = Get-MetricasCaptura (Read-CapturaPresentMon $csv $Proceso)
if (-not $m) { Remove-Item $csv -Force; throw 'Muy pocos frames: el juego estaba minimizado o en pausa. Repite la pasada.' }

[pscustomobject]@{
    Tipo = 'Juego'; Estado = $Estado; Fecha = (Get-Date).ToString('s'); Proceso = $Proceso
    Lugar = $Lugar; SegundosPedidos = $Segundos; Optimizado = $optimizado
} | ConvertTo-Json | Set-Content -Path ($csv -replace '\.csv$', '.json') -Encoding UTF8

Ok ("FPS promedio: {0}  |  1% low: {1}  |  0.1% low: {2}  |  Tirones: {3}%" -f $m.FpsPromedio, $m.Low1, $m.Low01, $m.TironesPct)
if ($null -ne $m.CargaGpuPct) { Ok ("GPU ocupada ~{0}% del tiempo de cada frame ({1})" -f $m.CargaGpuPct, $(if ($m.CargaGpuPct -ge 85) { 'limita la GPU' } else { 'limita la CPU' })) }
$total = $previas + 1
if ($total -lt 3) { Write-Host "`n  Llevas $total pasada(s) del $Estado. Recomendado: 3." -ForegroundColor Yellow }
else { Write-Host "`n  Llevas $total pasadas del $Estado. Listo para el informe (opcion 3 de Medir.cmd)." -ForegroundColor Green }
Pausa
