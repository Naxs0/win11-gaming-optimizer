<#
.SYNOPSIS
  Win11 Gaming Optimizer - optimizacion segura y reversible de Windows 11 para juegos.

.DESCRIPTION
  Antes de cambiar nada guarda un respaldo exacto en C:\ProgramData\Win11Gaming\respaldo.json
  y crea un punto de restauracion. Revertir.ps1 deshace todo usando ese respaldo.

  NUNCA toca: Windows Defender, firewall, activacion, Windows Update, Microsoft Store,
  Xbox/Game Bar, Edge/WebView2 ni anticheats (Easy Anti-Cheat, BattlEye, Vanguard).

.PARAMETER SoloVerificar
  No cambia nada: muestra el estado (Defender, activacion, RAM, paginacion, plan de energia...).

.PARAMETER Simular
  No cambia nada: muestra, uno por uno, todos los cambios que se HARIAN.

.PARAMETER PaginacionDisco
  Disco donde poner el archivo de paginacion principal (ej. 'F:'). Se deja uno pequeno en C:
  para que Windows pueda guardar informacion de errores graves.
  Sin esta opcion (y sin -PaginacionAuto) se muestra un menu para elegir, con explicacion.

.PARAMETER PaginacionAuto
  Elige automaticamente el mejor disco (SSD, con espacio, idealmente distinto al de Windows).

.PARAMETER PaginacionGB
  Tamano del archivo de paginacion principal en GB. 0 = segun tu RAM (recomendado).
  Nunca se reduce un archivo que ya era mas grande.

.PARAMETER ExcluirCarpetaJuegos
  Carpetas de juegos a excluir del analisis en tiempo real de Defender (mejora cargas).
  Defender sigue protegiendo todo lo demas. Se revierte con Revertir.ps1.

.PARAMETER DesactivarVBS
  Desactiva la "Integridad de memoria" (VBS/HVCI). Puede dar algo mas de rendimiento en
  juegos limitados por CPU, pero reduce la proteccion del kernel. Opcional y reversible.

.PARAMETER Desatendido
  No pide confirmacion ni espera Enter al final (para automatizar).

.EXAMPLE
  .\Optimizar.ps1 -Simular
.EXAMPLE
  .\Optimizar.ps1 -ExcluirCarpetaJuegos 'C:\Program Files\Roberts Space Industries','D:\SteamLibrary'
#>
[CmdletBinding()]
param(
    [switch] $SoloVerificar,
    [switch] $Simular,
    [string] $PaginacionDisco = '',
    [switch] $PaginacionAuto,
    [ValidateRange(0, 256)] [int] $PaginacionGB = 0,
    [string[]] $ExcluirCarpetaJuegos = @(),
    [switch] $DesactivarVBS,
    [switch] $Desatendido
)

$Version = '1.3.1'
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

# ---------------------------------------------------------------- elevar a admin
$esAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
# Desde .cmd las listas llegan como un solo texto "a,b": se separan aqui.
$ExcluirCarpetaJuegos = @($ExcluirCarpetaJuegos | ForEach-Object { $_ -split ',' } |
    ForEach-Object { $_.Trim().Trim('"') } | Where-Object { $_ })

if (-not $esAdmin -and -not ($SoloVerificar -or $Simular)) {
    # Se reconstruye la llamada como comando codificado para conservar listas y rutas con espacios.
    $partes = @("& '$($PSCommandPath -replace "'", "''")'")
    foreach ($k in $PSBoundParameters.Keys) {
        $v = $PSBoundParameters[$k]
        if ($v -is [switch]) { if ($v.IsPresent) { $partes += "-$k" } }
        elseif ($v -is [array]) { $partes += "-$k " + (($v | ForEach-Object { "'" + ($_ -replace "'", "''") + "'" }) -join ',') }
        else { $partes += "-$k '" + ("$v" -replace "'", "''") + "'" }
    }
    $cod = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($partes -join ' '))
    Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-EncodedCommand',$cod
    return
}

$dirDatos = Join-Path $env:ProgramData 'Win11Gaming'
$archivoRespaldo = Join-Path $dirDatos 'respaldo.json'
$cambia = -not ($SoloVerificar -or $Simular)
if ($cambia) {
    New-Item -ItemType Directory -Force -Path $dirDatos | Out-Null
    Start-Transcript -Path (Join-Path $dirDatos ("optimizar-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))) | Out-Null
}

function Paso($t)  { Write-Host "`n==> $t" -ForegroundColor Cyan }
function Ok($t)    { Write-Host "    [OK] $t" -ForegroundColor Green }
function Aviso($t) { Write-Host "    [!] $t" -ForegroundColor Yellow }
function Mal($t)   { Write-Host "    [X] $t" -ForegroundColor Red }
# Ejecuta un cambio, o solo lo describe en modo -Simular.
function Aplicar([string] $descripcion, [scriptblock] $accion) {
    $script:nCambios++
    if ($Simular) { Write-Host "    [SIMULAR] $descripcion" -ForegroundColor Magenta; return }
    try { & $accion; Ok $descripcion }
    catch { Aviso "$descripcion -> fallo: $($_.Exception.Message)" }
}

$cfg = Import-PowerShellDataFile (Join-Path $PSScriptRoot 'Config.psd1')
. (Join-Path $PSScriptRoot 'Paginacion.ps1')
$nCambios = 0

# ---------------------------------------------------------------- ajustes de registro
# Las opciones de accesibilidad son una suma de bits: solo se apaga el bit del ATAJO de teclado (4),
# conservando el resto de la configuracion del usuario.
function Get-FlagsSinAtajo([string] $clave, [int] $porDefecto) {
    $v = (Get-ItemProperty "HKCU:\Control Panel\Accessibility\$clave" -ErrorAction SilentlyContinue).Flags
    $n = 0
    if (-not [int]::TryParse("$v", [ref]$n)) { $n = $porDefecto }
    return [string]($n -band (-bnot 4))
}
$mm  = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$ajustesRegistro = @(
    # Telemetria, anuncios, IA
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; N='AllowTelemetry'; T='DWord'; V=0; D='Telemetria al minimo' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; N='DoNotShowFeedbackNotifications'; T='DWord'; V=1; D='Sin pedidos de feedback' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent'; N='DisableWindowsConsumerFeatures'; T='DWord'; V=1; D='Sin instalacion automatica de apps promocionadas' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; N='DisabledByGroupPolicy'; T='DWord'; V=1; D='Sin ID de publicidad' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot'; N='TurnOffWindowsCopilot'; T='DWord'; V=1; D='Copilot desactivado (equipo)' }
    @{ P='HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; N='TurnOffWindowsCopilot'; T='DWord'; V=1; D='Copilot desactivado (usuario)' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; N='DisableAIDataAnalysis'; T='DWord'; V=1; D='Recall: sin capturas' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; N='AllowRecallEnablement'; T='DWord'; V=0; D='Recall desactivado' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Dsh'; N='AllowNewsAndInterests'; T='DWord'; V=0; D='Widgets desactivados' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; N='AllowCortana'; T='DWord'; V=0; D='Cortana desactivada' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; N='ConnectedSearchUseWeb'; T='DWord'; V=0; D='Busqueda sin resultados web' }
    @{ P='HKCU:\Software\Policies\Microsoft\Windows\Explorer'; N='DisableSearchBoxSuggestions'; T='DWord'; V=1; D='Busqueda sin sugerencias Bing' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; N='DODownloadMode'; T='DWord'; V=0; D='Updates sin compartir ancho de banda P2P' }
    @{ P='HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; N='Enabled'; T='DWord'; V=0; D='Anuncios personalizados OFF' }
    @{ P=$cdm; N='SilentInstalledAppsEnabled'; T='DWord'; V=0; D='Sin apps instaladas en silencio' }
    @{ P=$cdm; N='SystemPaneSuggestionsEnabled'; T='DWord'; V=0; D='Sin sugerencias en Inicio' }
    @{ P=$cdm; N='SubscribedContent-338388Enabled'; T='DWord'; V=0; D='Sin sugerencias (338388)' }
    @{ P=$cdm; N='SubscribedContent-338389Enabled'; T='DWord'; V=0; D='Sin consejos (338389)' }
    @{ P=$cdm; N='SubscribedContent-353694Enabled'; T='DWord'; V=0; D='Sin sugerencias en Configuracion (353694)' }
    @{ P=$cdm; N='SubscribedContent-353696Enabled'; T='DWord'; V=0; D='Sin sugerencias en Configuracion (353696)' }
    @{ P=$adv; N='TaskbarDa'; T='DWord'; V=0; D='Boton Widgets oculto' }
    @{ P=$adv; N='ShowCopilotButton'; T='DWord'; V=0; D='Boton Copilot oculto' }
    @{ P=$adv; N='Start_IrisRecommendations'; T='DWord'; V=0; D='Sin recomendaciones en Inicio' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy'; N='LetAppsRunInBackground'; T='DWord'; V=2; D='Apps de la Tienda no corren en segundo plano' }
    # Juegos (MMCSS): mas prioridad de CPU/GPU para el juego en primer plano
    @{ P=$mm; N='SystemResponsiveness'; T='DWord'; V=10; D='MMCSS: 90% de CPU reservable para multimedia/juegos' }
    @{ P=$mm; N='NetworkThrottlingIndex'; T='DWord'; V=-1; D='MMCSS: sin limitacion de red durante multimedia' }
    @{ P="$mm\Tasks\Games"; N='GPU Priority'; T='DWord'; V=8; D='Juegos: prioridad de GPU alta' }
    @{ P="$mm\Tasks\Games"; N='Priority'; T='DWord'; V=6; D='Juegos: prioridad de CPU alta' }
    @{ P="$mm\Tasks\Games"; N='Scheduling Category'; T='String'; V='High'; D='Juegos: categoria de planificacion alta' }
    @{ P="$mm\Tasks\Games"; N='SFIO Priority'; T='String'; V='High'; D='Juegos: prioridad de disco alta' }
    # Game Mode ON, grabacion en segundo plano OFF
    @{ P='HKCU:\Software\Microsoft\GameBar'; N='AutoGameModeEnabled'; T='DWord'; V=1; D='Game Mode activado' }
    @{ P='HKCU:\Software\Microsoft\GameBar'; N='AllowAutoGameMode'; T='DWord'; V=1; D='Game Mode permitido' }
    @{ P='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'; N='AppCaptureEnabled'; T='DWord'; V=0; D='Grabacion en segundo plano OFF' }
    @{ P='HKCU:\System\GameConfigStore'; N='GameDVR_Enabled'; T='DWord'; V=0; D='Game DVR OFF' }
    @{ P='HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'; N='HwSchMode'; T='DWord'; V=2; D='GPU scheduling por hardware (si la GPU lo soporta)' }
    # Raton 1:1
    @{ P='HKCU:\Control Panel\Mouse'; N='MouseSpeed'; T='String'; V='0'; D='Raton sin aceleracion' }
    @{ P='HKCU:\Control Panel\Mouse'; N='MouseThreshold1'; T='String'; V='0'; D='Raton sin aceleracion (umbral 1)' }
    @{ P='HKCU:\Control Panel\Mouse'; N='MouseThreshold2'; T='String'; V='0'; D='Raton sin aceleracion (umbral 2)' }
    # Teclas especiales: que Shift (5 veces / mantenido) o Bloq Num no abran ventanas en pleno juego.
    # Solo se desactiva el ATAJO de teclado; las funciones siguen disponibles en Accesibilidad.
    @{ P='HKCU:\Control Panel\Accessibility\StickyKeys'; N='Flags'; T='String'; V=(Get-FlagsSinAtajo 'StickyKeys' 510); D='Teclas especiales: Shift x5 ya no abre la ventana en pleno juego' }
    @{ P='HKCU:\Control Panel\Accessibility\Keyboard Response'; N='Flags'; T='String'; V=(Get-FlagsSinAtajo 'Keyboard Response' 126); D='Teclas filtro: mantener Shift ya no abre la ventana en pleno juego' }
    @{ P='HKCU:\Control Panel\Accessibility\ToggleKeys'; N='Flags'; T='String'; V=(Get-FlagsSinAtajo 'ToggleKeys' 62); D='Teclas de alternancia: mantener Bloq Num ya no abre ventana' }
    # "Finalizar tarea" al hacer clic derecho en la barra de tareas (cerrar un juego congelado)
    @{ P="$adv\TaskbarDeveloperSettings"; N='TaskbarEndTask'; T='DWord'; V=1; D='Clic derecho en la barra de tareas: opcion "Finalizar tarea"' }
    # Historial de actividad: no registrar ni subir lo que haces
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; N='PublishUserActivities'; T='DWord'; V=0; D='Historial de actividad: no se registra' }
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; N='UploadUserActivities'; T='DWord'; V=0; D='Historial de actividad: no se sube a Microsoft' }
    # Sin apps "acompanantes" ni publicidad al conectar un dispositivo (monitor, teclado, raton...)
    @{ P='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Device Metadata'; N='PreventDeviceMetadataFromNetwork'; T='DWord'; V=1; D='Sin apps acompanantes al conectar dispositivos' }
    # WPBT: el fabricante del PC no puede ejecutar programas desde la BIOS al arrancar
    @{ P='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'; N='DisableWpbtExecution'; T='DWord'; V=1; D='WPBT: el fabricante no puede instalar programas desde la BIOS' }
)
if ($DesactivarVBS) {
    $ajustesRegistro += @{ P='HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; N='Enabled'; T='DWord'; V=0; D='Integridad de memoria OFF' }
    $ajustesRegistro += @{ P='HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'; N='EnableVirtualizationBasedSecurity'; T='DWord'; V=0; D='VBS OFF' }
}

function Leer-Valor($ruta, $nombre) {
    if (-not (Test-Path $ruta)) { return $null }
    $item = Get-Item -Path $ruta
    if ($item.GetValueNames() -notcontains $nombre) { return $null }
    return @{ Valor = $item.GetValue($nombre, $null, 'DoNotExpandEnvironmentNames')
              Tipo  = $item.GetValueKind($nombre).ToString() }
}
function Separar-Tarea($t) {
    $i = $t.LastIndexOf('\')
    return @{ Ruta = $t.Substring(0, $i + 1); Nombre = $t.Substring($i + 1) }
}
function Nuevo-RegistroRespaldo($r) {
    $v = Leer-Valor $r.P $r.N
    return [pscustomobject]@{ Ruta = $r.P; Nombre = $r.N; Existia = [bool]$v
        Valor = $(if ($v) { $v.Valor } else { $null }); Tipo = $(if ($v) { $v.Tipo } else { $null }) }
}
function Es-Quitable($nombre) {
    ($cfg.AppsAEliminar | Where-Object { $nombre -like "$_*" }) -and
    -not ($cfg.AppsProtegidas | Where-Object { $nombre -like "$_*" })
}

# ================================================================ ESTADO
function Mostrar-Estado {
    Paso 'Estado del sistema'
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        if ($mp.AntivirusEnabled -and $mp.RealTimeProtectionEnabled) {
            Ok ("Windows Defender activo (firmas del {0:yyyy-MM-dd})" -f $mp.AntivirusSignatureLastUpdated)
        } else { Mal 'Windows Defender NO esta activo en tiempo real' }
    } catch { Aviso 'No se pudo consultar Defender (otro antivirus instalado?)' }

    $lic = Get-CimInstance SoftwareLicensingProduct -Filter `
        "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($lic.LicenseStatus -eq 1) { Ok "Windows activado ($($lic.Name))" }
    else { Aviso 'Windows NO esta activado (Configuracion > Sistema > Activacion)' }

    $cs = Get-CimInstance Win32_ComputerSystem
    $os = Get-CimInstance Win32_OperatingSystem
    $ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB)
    $usadaGB = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 1)
    Ok "RAM: $ramGB GB en total, $usadaGB GB en uso"

    $ep = Get-EstadoPaginacion
    $recGB = Get-PaginacionRecomendadaGB $ramGB
    $pf = @(Get-CimInstance Win32_PageFileUsage)
    $totalGB = [math]::Round((($pf | Measure-Object AllocatedBaseSize -Sum).Sum) / 1024)
    if (-not $ep.Automatica -and -not $ep.Archivos) {
        Mal 'Archivo de paginacion DESACTIVADO: muchos juegos pueden cerrarse de golpe.'
    } else { Ok ("Archivo de paginacion: {0} (en uso ahora: {1} GB)" -f (Format-EstadoPaginacion $ep), $totalGB) }
    $sugerir = $false
    if (-not $ep.Automatica -and -not $ep.Archivos) { $sugerir = $true }
    elseif (-not $ep.Automatica -and $totalGB -lt $recGB) { Aviso "Para juegos pesados con $ramGB GB de RAM conviene unos $recGB GB de paginacion"; $sugerir = $true }
    elseif ($ep.Automatica -and $ramGB -le 16) { Aviso 'Con 16 GB de RAM o menos, la paginacion automatica suele quedarse corta en juegos pesados'; $sugerir = $true }
    $libreC = [math]::Floor((Get-Volume -DriveLetter $env:SystemDrive.Substring(0, 1)).SizeRemaining / 1GB)
    if ($libreC -lt 20) { Aviso "Solo quedan $libreC GB libres en $($env:SystemDrive): la paginacion puede quedarse sin espacio"; $sugerir = $true }
    $soloC = -not $ep.Automatica -and -not ($ep.Archivos | Where-Object { $_.Name -notlike "$($env:SystemDrive)*" })
    if ($ep.Automatica -or $soloC) {
        $mejor = Get-DiscosPaginacion $recGB $ep | Where-Object { $_.Apto -and -not $_.EsSistema -and $_.Motivo -like 'otro disco*' } | Select-Object -First 1
        if ($mejor) { Aviso ("Tienes otro SSD con espacio ({0} {1}): mover alli la paginacion libera al disco de Windows" -f $mejor.Letra, $mejor.Tipo); $sugerir = $true }
    }
    if ($sugerir) { Aviso 'Sugerencia: ejecuta Optimizar.cmd y elige el disco en el paso "Archivo de paginacion".' }

    $plan = (powercfg /getactivescheme) -replace '.*\((.*)\).*', '$1'
    Ok "Plan de energia: $plan"

    $hags = Leer-Valor 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
    if ($hags.Valor -eq 2) { Ok 'GPU scheduling por hardware: activado' } else { Aviso 'GPU scheduling por hardware: desactivado' }
    $gm = Leer-Valor 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled'
    if ($null -eq $gm -or $gm.Valor -eq 1) { Ok 'Game Mode: activado' } else { Aviso 'Game Mode: desactivado' }
    try {
        $dg = Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop
        if ($dg.SecurityServicesRunning -contains 2) { Ok 'Integridad de memoria (HVCI): activa (mas seguro)' }
        else { Ok 'Integridad de memoria (HVCI): inactiva' }
    } catch { }

    Ok ("Procesos: {0}   |   Servicios en ejecucion: {1}" -f (Get-Process).Count,
        (Get-Service | Where-Object Status -eq 'Running').Count)
    if (Test-Path $archivoRespaldo) { Ok "Optimizacion aplicada (respaldo en $archivoRespaldo)" }
}

Write-Host "Win11 Gaming Optimizer v$Version" -ForegroundColor White
Write-Host 'Hecho por Naxs0 con ayuda de IA - github.com/Naxs0/win11-gaming-optimizer' -ForegroundColor DarkGray
if ($SoloVerificar) {
    Mostrar-Estado
    if (-not $Desatendido) { Read-Host "`nPresiona Enter para salir" | Out-Null }
    return
}
if ($Simular) {
    Write-Host 'MODO SIMULACION: no se cambiara nada.' -ForegroundColor Magenta
    if (-not $esAdmin) { Aviso 'Sin permisos de administrador: la lista de apps puede quedar incompleta.' }
}
elseif (-not $Desatendido) {
    Write-Host @'

Se aplicaran ajustes de gaming. Antes se guarda un respaldo y un punto de restauracion.
NO se tocan: Defender, firewall, activacion, Windows Update, Tienda, Xbox ni anticheats.
Todo se puede deshacer con Revertir.cmd
'@
    if ((Read-Host 'Continuar? (S/N)') -notmatch '^[sSyY]') { return }
}

# ================================================================ 1. RESPALDO
Paso 'Respaldo de la configuracion actual'
if ($Simular -and (Test-Path $archivoRespaldo)) {
    Ok 'Ya existe un respaldo: se conservaria el original'
} elseif ($Simular) {
    Write-Host "    [SIMULAR] Guardar respaldo en $archivoRespaldo y crear punto de restauracion" -ForegroundColor Magenta
} else {
    if (Test-Path $archivoRespaldo) {
        $respaldo = Get-Content $archivoRespaldo -Raw | ConvertFrom-Json
        Ok "Ya existe un respaldo del $($respaldo.Fecha): se conserva el original"
    } else {
        $guidPlan = [regex]::Match((powercfg /getactivescheme) -join ' ', '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}').Value
        $respaldo = [pscustomobject]@{
            Version     = $Version
            Fecha       = (Get-Date).ToString('s')
            PlanEnergia = $guidPlan
            Hibernacion = (Leer-Valor 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled').Valor
            Servicios   = @()
            Tareas      = @()
            Registro    = @()
            Paginacion  = Get-EstadoPaginacion
        }
        $respaldo.Servicios = @(foreach ($s in $cfg.ServiciosDesactivar + $cfg.ServiciosManual) {
            $v = Leer-Valor "HKLM:\SYSTEM\CurrentControlSet\Services\$s" 'Start'
            if ($v) { [pscustomobject]@{ Nombre = $s; Start = $v.Valor } }
        })
        $respaldo.Tareas = @(foreach ($t in $cfg.TareasDesactivar) {
            $x = Separar-Tarea $t
            $tarea = Get-ScheduledTask -TaskPath $x.Ruta -TaskName $x.Nombre -ErrorAction SilentlyContinue
            if ($tarea) { [pscustomobject]@{ Ruta = $x.Ruta; Nombre = $x.Nombre; Estado = $tarea.State.ToString() } }
        })
        $respaldo.Registro = @(foreach ($r in $ajustesRegistro) { Nuevo-RegistroRespaldo $r })
    }
    # Respaldos de versiones anteriores no guardaban la paginacion: se agrega el estado actual
    if (-not ($respaldo.PSObject.Properties.Name -contains 'Paginacion')) {
        $respaldo | Add-Member -NotePropertyName Paginacion -NotePropertyValue (Get-EstadoPaginacion)
    }
    # Ajustes nuevos (ej. -DesactivarVBS en una segunda ejecucion) tambien se respaldan
    $claves = @($respaldo.Registro | ForEach-Object { "$($_.Ruta)|$($_.Nombre)" })
    $nuevos = @($ajustesRegistro | Where-Object { $claves -notcontains "$($_.P)|$($_.N)" })
    if ($nuevos.Count) { $respaldo.Registro = @($respaldo.Registro) + @($nuevos | ForEach-Object { Nuevo-RegistroRespaldo $_ }) }
    $respaldo | ConvertTo-Json -Depth 5 | Set-Content -Path $archivoRespaldo -Encoding UTF8
    Ok "Respaldo guardado en $archivoRespaldo"

    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
        $frec = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
        Set-ItemProperty -Path $frec -Name SystemRestorePointCreationFrequency -Value 0 -Type DWord
        Checkpoint-Computer -Description 'Antes de Win11 Gaming Optimizer' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
        Remove-ItemProperty -Path $frec -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue
        Ok 'Punto de restauracion creado'
    } catch { Aviso "No se pudo crear el punto de restauracion: $($_.Exception.Message)" }
}

# ================================================================ 2. APPS
Paso 'Apps preinstaladas innecesarias'
$hayApps = $false
$instaladas = if ($esAdmin) { Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue } else { Get-AppxPackage }
foreach ($p in $instaladas) {
    if (Es-Quitable $p.Name) {
        $hayApps = $true
        $full = $p.PackageFullName
        Aplicar "Quitar app: $($p.Name)" { Remove-AppxPackage -Package $full -AllUsers -ErrorAction Stop }
    }
}
$provisionadas = @()
if ($esAdmin) { try { $provisionadas = Get-AppxProvisionedPackage -Online -ErrorAction Stop } catch { Aviso 'No se pudo leer la lista de apps para usuarios nuevos' } }
foreach ($p in $provisionadas) {
    if (Es-Quitable $p.DisplayName) {
        $hayApps = $true
        $pkg = $p.PackageName
        Aplicar "No reinstalar en usuarios nuevos: $($p.DisplayName)" {
            Remove-AppxProvisionedPackage -Online -PackageName $pkg -ErrorAction Stop | Out-Null }
    }
}
if (-not $hayApps) { Ok 'No hay apps innecesarias instaladas' }

# ================================================================ 3. SERVICIOS
Paso 'Servicios innecesarios'
foreach ($s in $cfg.ServiciosDesactivar + $cfg.ServiciosManual) {
    if ($cfg.ServiciosProtegidos -contains $s) { continue }
    $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
    if (-not $svc) { continue }
    $desactivar = $cfg.ServiciosDesactivar -contains $s
    $valor = if ($desactivar) { 4 } else { 3 }
    $actual = (Leer-Valor "HKLM:\SYSTEM\CurrentControlSet\Services\$s" 'Start').Valor
    if ($actual -eq $valor) { continue }
    $nombreSvc = $s
    Aplicar ("{0} ({1}) -> {2}" -f $s, $svc.DisplayName, $(if ($desactivar) { 'desactivado' } else { 'manual' })) {
        Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$nombreSvc" -Name Start -Value $valor -Type DWord -ErrorAction Stop
        if ($desactivar -and $svc.Status -eq 'Running') { Stop-Service -Name $nombreSvc -Force -ErrorAction SilentlyContinue }
    }
}

# ================================================================ 4. TAREAS
Paso 'Tareas programadas de telemetria'
foreach ($t in $cfg.TareasDesactivar) {
    $x = Separar-Tarea $t
    $tarea = Get-ScheduledTask -TaskPath $x.Ruta -TaskName $x.Nombre -ErrorAction SilentlyContinue
    if ($tarea -and $tarea.State -ne 'Disabled') {
        Aplicar "Desactivar tarea: $($x.Nombre)" {
            Disable-ScheduledTask -TaskPath $x.Ruta -TaskName $x.Nombre -ErrorAction Stop | Out-Null }
    }
}

# ================================================================ 5. REGISTRO
Paso 'Ajustes de registro'
foreach ($r in $ajustesRegistro) {
    $actual = Leer-Valor $r.P $r.N
    if ($actual -and "$($actual.Valor)" -eq "$($r.V)") { continue }
    if ($actual -and $r.V -eq -1 -and $actual.Valor -eq -1) { continue }
    $aj = $r
    Aplicar $r.D {
        if (-not (Test-Path $aj.P)) { New-Item -Path $aj.P -Force | Out-Null }
        New-ItemProperty -Path $aj.P -Name $aj.N -PropertyType $aj.T -Value $aj.V -Force -ErrorAction Stop | Out-Null
    }
}

# ================================================================ 6. ENERGIA
Paso 'Energia'
# El patron no depende del idioma de Windows ("GUID:" / "GUID de plan de energia:")
$existente = powercfg /list | Select-String -Pattern '([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\s+\((.+?)\)' |
    Where-Object { $_.Matches[0].Groups[2].Value -match 'Win11 Gaming' } | Select-Object -First 1
$activo = [regex]::Match((powercfg /getactivescheme) -join ' ', '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}').Value
if (-not $existente -or $existente.Matches[0].Groups[1].Value -ne $activo) {
    Aplicar 'Plan de energia "Win11 Gaming (maximo rendimiento)"' {
        if ($existente) { $guid = $existente.Matches[0].Groups[1].Value }
        else {
            $salida = powercfg /duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>$null
            $guid = [regex]::Match(($salida -join ' '), '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}').Value
            if (-not $guid) {   # equipos que no admiten "Maximo rendimiento": se parte de "Alto rendimiento"
                $salida = powercfg /duplicatescheme 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>$null
                $guid = [regex]::Match(($salida -join ' '), '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}').Value
            }
            if (-not $guid) { throw 'powercfg no pudo crear el plan' }
            powercfg /changename $guid 'Win11 Gaming (maximo rendimiento)' | Out-Null
        }
        powercfg /setactive $guid
        if ($LASTEXITCODE -ne 0) { throw "powercfg /setactive devolvio $LASTEXITCODE" }
    }
}
if (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue) {
    Aviso 'Portatil detectado: este plan gasta mas bateria. Ideal para jugar enchufado.'
}
if ((Leer-Valor 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' 'HibernateEnabled').Valor -ne 0) {
    Aplicar 'Hibernacion e inicio rapido OFF (libera espacio en disco, arranques mas limpios)' {
        powercfg /hibernate off | Out-Null }
}

# ================================================================ 7. PAGINACION
Paso 'Archivo de paginacion (memoria virtual)'
$ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
$tamGB = if ($PaginacionGB -gt 0) { $PaginacionGB } else { Get-PaginacionRecomendadaGB $ram }
$estadoPag = Get-EstadoPaginacion
$discos = Get-DiscosPaginacion $tamGB $estadoPag
$elegido = $null

if ($PaginacionDisco) {
    $letra = $PaginacionDisco.Substring(0, 1).ToUpper() + ':'
    $elegido = $discos | Where-Object Letra -eq $letra | Select-Object -First 1
    if (-not $elegido) { Aviso "El disco $letra no existe o no es un disco interno"; $elegido = $null }
    elseif (-not $elegido.Apto) { Aviso "El disco $letra no es apto: $($elegido.Motivo)"; $elegido = $null }
} elseif ($PaginacionAuto -or $Simular -or -not $Desatendido) {
    $recomendado = Show-DiscosPaginacion $discos $estadoPag $ram $tamGB
    if ($PaginacionAuto -or $Simular) { $elegido = $recomendado }
    else {
        $planRec = if ($recomendado) { New-PlanPaginacion $recomendado.Letra $tamGB $estadoPag }
        if ($planRec -and (Test-MismaPaginacion $planRec $estadoPag)) {
            Write-Host "`n  Tu configuracion actual ya coincide con la recomendada." -ForegroundColor Green
        } elseif ($recomendado) {
            Write-Host ("`n  Con la opcion recomendada quedaria: {0}" -f (Format-EstadoPaginacion $planRec)) -ForegroundColor Green
        }
        Write-Host '  Escribe el numero del disco, Enter = recomendado, 0 = no cambiar nada'
        while ($true) {
            $resp = (Read-Host '  Opcion').Trim()
            if ($resp -eq '') { $elegido = $recomendado; break }
            if ($resp -eq '0') { break }
            $n = 0
            if ([int]::TryParse($resp, [ref]$n) -and $n -ge 1 -and $n -le $discos.Count) {
                if ($discos[$n - 1].Apto) { $elegido = $discos[$n - 1]; break }
                Aviso "Ese disco no es apto: $($discos[$n - 1].Motivo)"
            } else { Aviso 'Opcion no valida' }
        }
    }
}

if ($elegido) {
    $plan = New-PlanPaginacion $elegido.Letra $tamGB $estadoPag
    if (Test-MismaPaginacion $plan $estadoPag) { Ok ("Sin cambios: ya esta en {0}" -f (Format-EstadoPaginacion $estadoPag)) }
    else {
        $planAplicar = $plan
        Aplicar ("Paginacion: {0}  ->  {1} (al reiniciar)" -f (Format-EstadoPaginacion $estadoPag), (Format-EstadoPaginacion $plan)) {
            Set-ConfigPaginacion $planAplicar }
    }
} elseif (-not $estadoPag.Automatica -and -not $estadoPag.Archivos) {
    Aplicar 'La paginacion estaba DESACTIVADA: se vuelve a automatica (evita cierres de juegos)' {
        Set-ConfigPaginacion ([pscustomobject]@{ Automatica = $true; Archivos = @() }) }
} else { Ok ("Sin cambios: {0}" -f (Format-EstadoPaginacion $estadoPag)) }
# ================================================================ 8. DEFENDER
if ($ExcluirCarpetaJuegos.Count -gt 0) {
    Paso 'Exclusiones de Defender para carpetas de juegos'
    foreach ($c in $ExcluirCarpetaJuegos) {
        $carpeta = $c
        Aplicar "Excluir del analisis en tiempo real: $c" {
            if (-not (Test-Path $carpeta)) { Aviso "La carpeta no existe (se excluye igual): $carpeta" }
            Add-MpPreference -ExclusionPath $carpeta -ErrorAction Stop
            Add-Content -Path (Join-Path $dirDatos 'exclusiones.txt') -Value $carpeta
        }
    }
}

# ================================================================ FIN
if ($Simular) {
    if ($nCambios -eq 0) { Write-Host "`nSimulacion terminada: tu sistema ya esta optimizado, no hay nada que cambiar." -ForegroundColor Green }
    else { Write-Host "`nSimulacion terminada: se harian $nCambios cambios. No se cambio nada todavia; ejecuta Optimizar.cmd para aplicarlos." -ForegroundColor Magenta }
    if (-not $Desatendido) { Read-Host "`nPresiona Enter para salir" | Out-Null }
    return
}
Mostrar-Estado
Write-Host "`n=====================================================" -ForegroundColor Green
Write-Host ' Listo. REINICIA el PC para que todo se aplique.' -ForegroundColor Green
Write-Host ' Para deshacer: Revertir.cmd' -ForegroundColor Green
Write-Host ' Te sirvio? Puedes apoyar el proyecto en ko-fi.com/naxs0' -ForegroundColor Green
Write-Host '=====================================================' -ForegroundColor Green
Stop-Transcript | Out-Null
if (-not $Desatendido) { Read-Host "`nPresiona Enter para salir" | Out-Null }
