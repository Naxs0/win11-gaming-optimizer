<#
  Prueba de integracion (se ejecuta en GitHub Actions, en una maquina Windows desechable).
  1. Simular   -> no debe cambiar nada.
  2. Optimizar -> los cambios deben aplicarse y Defender seguir activo.
  3. Revertir  -> todo debe volver exactamente al estado inicial.
  Ejecutar SOLO en una maquina de pruebas.
#>
$ErrorActionPreference = 'Stop'
$src = Join-Path (Split-Path $PSScriptRoot -Parent) 'src'
$fallos = 0

function Leer($ruta, $nombre) {
    if (-not (Test-Path $ruta)) { return '<ausente>' }
    $i = Get-Item $ruta
    if ($i.GetValueNames() -notcontains $nombre) { return '<ausente>' }
    return "$($i.GetValue($nombre))"
}
$claves = @(
    @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection', 'AllowTelemetry')
    @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot', 'TurnOffWindowsCopilot')
    @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile', 'SystemResponsiveness')
    @('HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games', 'GPU Priority')
    @('HKCU:\System\GameConfigStore', 'GameDVR_Enabled')
    @('HKCU:\Control Panel\Mouse', 'MouseSpeed')
    @('HKLM:\SYSTEM\CurrentControlSet\Services\DiagTrack', 'Start')
    @('HKLM:\SYSTEM\CurrentControlSet\Services\RemoteRegistry', 'Start')
    @('HKCU:\Control Panel\Accessibility\StickyKeys', 'Flags')
    @('HKCU:\Control Panel\Accessibility\Keyboard Response', 'Flags')
    @('HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager', 'DisableWpbtExecution')
    @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\System', 'PublishUserActivities')
    @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings', 'TaskbarEndTask')
)
function Foto {
    $f = [ordered]@{}
    foreach ($c in $claves) { $f["$($c[0])\$($c[1])"] = Leer $c[0] $c[1] }
    $cs = Get-CimInstance Win32_ComputerSystem
    $f['Paginacion'] = "auto=$($cs.AutomaticManagedPagefile); " + ((Get-CimInstance Win32_PageFileSetting | ForEach-Object { "$($_.Name)=$($_.InitialSize)/$($_.MaximumSize)" }) -join ' ')
    $f['PlanEnergia'] = [regex]::Match((powercfg /getactivescheme) -join ' ', '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}').Value
    return $f
}
function Comparar($a, $b, $titulo) {
    $dif = @($a.Keys | Where-Object { $a[$_] -ne $b[$_] })
    if ($dif.Count) {
        Write-Host "FALLO [$titulo]:" -ForegroundColor Red
        $dif | ForEach-Object { Write-Host "   $_ : antes='$($a[$_])' despues='$($b[$_])'" }
        $script:fallos++
    } else { Write-Host "OK [$titulo]" -ForegroundColor Green }
}
function Afirmar($condicion, $texto) {
    if ($condicion) { Write-Host "OK  $texto" -ForegroundColor Green }
    else { Write-Host "FALLO  $texto" -ForegroundColor Red; $script:fallos++ }
}

$inicial = Foto
Write-Host "Estado inicial:"; $inicial.GetEnumerator() | ForEach-Object { "   $($_.Key) = $($_.Value)" }

Write-Host "`n### 1. Simular" -ForegroundColor Cyan
& "$src\Optimizar.ps1" -Simular -Desatendido
Comparar $inicial (Foto) 'Simular no cambia nada'
Afirmar (-not (Test-Path "$env:ProgramData\Win11Gaming\respaldo.json")) 'Simular no crea respaldo'

Write-Host "`n### 1b. Simular con deteccion automatica de disco para la paginacion" -ForegroundColor Cyan
& "$src\Optimizar.ps1" -Simular -Desatendido -PaginacionAuto
Comparar $inicial (Foto) 'Simular -PaginacionAuto no cambia nada'

Write-Host "`n### 2. Optimizar" -ForegroundColor Cyan
& "$src\Optimizar.ps1" -Desatendido -ExcluirCarpetaJuegos 'C:\Juegos Prueba\A', 'C:\Juegos Prueba\B' -PaginacionDisco C: -PaginacionGB 6
$pfs = @(Get-CimInstance Win32_PageFileSetting)
Afirmar ((-not (Get-CimInstance Win32_ComputerSystem).AutomaticManagedPagefile) -and $pfs.Count -eq 1 -and $pfs[0].Name -like 'C:*' -and $pfs[0].MaximumSize -ge 6144) 'Paginacion movida a C: con tamano fijo'
Afirmar (Test-Path "$env:ProgramData\Win11Gaming\respaldo.json") 'Se creo el respaldo'
Afirmar ((Leer 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry') -eq '0') 'Telemetria al minimo'
Afirmar ((Leer 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled') -eq '0') 'Game DVR desactivado'
Afirmar ((Leer 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'GPU Priority') -eq '8') 'Prioridad GPU de juegos'
Afirmar ((Leer 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' 'DisableWpbtExecution') -eq '1') 'WPBT desactivado'
Afirmar ((Leer 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'PublishUserActivities') -eq '0') 'Historial de actividad desactivado'
Afirmar ((Leer 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings' 'TaskbarEndTask') -eq '1') 'Finalizar tarea en la barra'
$sk = [int](Leer 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags')
Afirmar (($sk -band 4) -eq 0) "Atajo de Teclas especiales apagado (Flags $sk)"
if (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\DiagTrack') {
    Afirmar ((Leer 'HKLM:\SYSTEM\CurrentControlSet\Services\DiagTrack' 'Start') -eq '4') 'DiagTrack desactivado'
}
$excl = @((Get-MpPreference).ExclusionPath)
Afirmar (($excl -contains 'C:\Juegos Prueba\A') -and ($excl -contains 'C:\Juegos Prueba\B')) 'Dos exclusiones de Defender con espacios'
foreach ($svc in 'WinDefend','wuauserv','mpssvc') {
    $s = Get-Service $svc -ErrorAction SilentlyContinue
    if ($s) { Afirmar ($s.StartType -ne 'Disabled') "Servicio protegido intacto: $svc" }
}

Write-Host "`n### 2b. Optimizar de nuevo (idempotente)" -ForegroundColor Cyan
& "$src\Optimizar.ps1" -Desatendido
Afirmar (Test-Path "$env:ProgramData\Win11Gaming\respaldo.json") 'El respaldo original se conserva'

Write-Host "`n### 3. Revertir" -ForegroundColor Cyan
& "$src\Revertir.ps1" -Desatendido
Comparar $inicial (Foto) 'Revertir deja todo como al inicio'
Afirmar (-not (Test-Path "$env:ProgramData\Win11Gaming\respaldo.json")) 'Respaldo eliminado tras revertir'
$excl = @((Get-MpPreference).ExclusionPath)
Afirmar (-not ($excl -contains 'C:\Juegos Prueba\A')) 'Exclusiones de Defender quitadas'

Write-Host ''
if ($fallos) { Write-Host "$fallos prueba(s) fallaron" -ForegroundColor Red; exit 1 }
Write-Host 'Todas las pruebas pasaron' -ForegroundColor Green
exit 0
