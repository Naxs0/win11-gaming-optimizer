# ============================================================================
#  Archivo de paginacion (memoria virtual): deteccion de discos y eleccion.
#  Lo usan Optimizar.ps1 y Revertir.ps1 (se carga con ". .\Paginacion.ps1").
# ============================================================================

$script:TextoPaginacion = @'
  Que es: cuando la RAM se llena, Windows usa una parte del disco como "RAM de reserva".
  Los juegos pesados (ej. Star Citizen) la usan mucho: si es pequena o el disco se queda
  sin espacio, el juego se cierra de golpe o el PC se congela.
  Lo ideal: un SSD rapido, con espacio de sobra y, si se puede, distinto al de Windows,
  dejando un archivo pequeno en C: para que Windows guarde informacion si hay un error grave.
  Nunca conviene un disco mecanico (HDD, lento) ni un disco USB/externo (si se desconecta,
  Windows puede colgarse). Los cambios se aplican al reiniciar.
'@

function Get-EstadoPaginacion {
    $cs = Get-CimInstance Win32_ComputerSystem
    [pscustomobject]@{
        Automatica = [bool]$cs.AutomaticManagedPagefile
        Archivos   = @(Get-CimInstance Win32_PageFileSetting | ForEach-Object {
            [pscustomobject]@{ Name = $_.Name; InitialMB = [int]$_.InitialSize; MaxMB = [int]$_.MaximumSize } })
    }
}

function Format-EstadoPaginacion($estado) {
    if ($estado.Automatica) { return 'automatica (la administra Windows)' }
    if (-not $estado.Archivos) { return 'DESACTIVADA' }
    return (($estado.Archivos | ForEach-Object {
        $l = $_.Name.Substring(0, 2)
        if ($_.MaxMB -gt 0) { "{0} {1} GB" -f $l, [math]::Round($_.MaxMB / 1024) } else { "$l (tamano automatico)" }
    }) -join ' + ')
}

# Tamano total recomendado segun la RAM (RAM + paginacion >= ~48 GB para juegos pesados).
function Get-PaginacionRecomendadaGB([int] $ramGB) {
    if ($ramGB -le 8)  { return 24 }
    if ($ramGB -le 16) { return 32 }
    if ($ramGB -le 32) { return 24 }
    return 16
}

function Get-TamanoActualGB($estado, [string] $letra) {
    $a = $estado.Archivos | Where-Object { $_.Name -like "$letra*" } | Select-Object -First 1
    if ($a -and $a.MaxMB -gt 0) { return [math]::Round($a.MaxMB / 1024) }
    return 0
}

# Lista los discos con letra, su tipo, espacio libre y si sirven para la paginacion.
function Get-DiscosPaginacion([int] $tamanoGB, $estado) {
    $letraSistema = $env:SystemDrive.Substring(0, 1)
    $discoSistema = (Get-Partition -DriveLetter $letraSistema -ErrorAction SilentlyContinue).DiskNumber
    $fisicos = @(Get-PhysicalDisk -ErrorAction SilentlyContinue)
    $lista = foreach ($v in Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' }) {
        $letra = "$($v.DriveLetter)"
        $part  = Get-Partition -DriveLetter $letra -ErrorAction SilentlyContinue
        $disco = if ($part) { Get-Disk -Number $part.DiskNumber -ErrorAction SilentlyContinue }
        $fis   = if ($part) { $fisicos | Where-Object { "$($_.DeviceId)" -eq "$($part.DiskNumber)" } | Select-Object -First 1 }
        $bus   = "$($disco.BusType)"
        $media = "$($fis.MediaType)"
        $tipo  = if ($bus -in 'USB','SD','MMC') { "Externo ($bus)" }
                 elseif ($media -eq 'HDD') { 'HDD (mecanico)' }
                 elseif ($bus -eq 'NVMe') { 'SSD NVMe' }
                 elseif ($media -eq 'SSD') { 'SSD SATA' }
                 else { 'Desconocido' }
        $esSistema = ($letra -eq $letraSistema)
        $mismoFisico = (-not $esSistema) -and ($null -ne $part) -and ($part.DiskNumber -eq $discoSistema)
        $libreGB = [math]::Floor($v.SizeRemaining / 1GB)
        $totalGB = [math]::Floor($v.Size / 1GB)
        # Lo que ya ocupa la paginacion actual en ese disco cuenta como disponible
        $libreReal = $libreGB + (Get-TamanoActualGB $estado $letra)
        $necesario = $tamanoGB + [math]::Max(15, [math]::Ceiling($totalGB * 0.10))

        $apto = $true; $motivo = ''
        if ($v.FileSystem -ne 'NTFS') { $apto = $false; $motivo = "no es NTFS ($($v.FileSystem))" }
        elseif ($tipo -like 'Externo*') { $apto = $false; $motivo = 'disco USB/externo: si se desconecta, Windows puede colgarse' }
        elseif ($tipo -like 'HDD*') { $apto = $false; $motivo = 'disco mecanico: mucho mas lento que un SSD' }
        elseif ($libreReal -lt $necesario) { $apto = $false; $motivo = "poco espacio: necesita $necesario GB libres" }
        elseif ($esSistema) { $motivo = 'es el disco de Windows (funciona, pero compite con el sistema)' }
        elseif ($mismoFisico) { $motivo = 'otra particion del MISMO SSD que Windows (ayuda poco)' }
        elseif ($tipo -eq 'Desconocido') { $motivo = 'tipo de disco desconocido' }
        else { $motivo = 'otro disco, rapido y con espacio' }

        $puntaje = 0
        if ($apto) {
            $puntaje = 1000
            if (-not $esSistema -and -not $mismoFisico) { $puntaje += 500 } elseif ($mismoFisico) { $puntaje += 100 }
            if ($tipo -eq 'SSD NVMe') { $puntaje += 200 } elseif ($tipo -eq 'SSD SATA') { $puntaje += 100 }
            $puntaje += [math]::Min($libreGB, 999) / 10
        }
        [pscustomobject]@{ Letra = "$($letra):"; Etiqueta = $v.FileSystemLabel; Tipo = $tipo; LibreGB = $libreGB
            TotalGB = $totalGB; EsSistema = $esSistema; Apto = $apto; Motivo = $motivo; Puntaje = $puntaje }
    }
    return @($lista | Sort-Object -Property @{ e = 'Puntaje'; Descending = $true }, Letra)
}

# Arma la configuracion propuesta para un disco elegido.
function New-PlanPaginacion([string] $letra, [int] $tamanoGB, $estado) {
    $letra = $letra.Substring(0, 1).ToUpper()
    $letraSistema = $env:SystemDrive.Substring(0, 1).ToUpper()
    # Nunca se achica lo que ya tenias: se respeta el tamano del disco elegido y el total previo
    $actual = Get-TamanoActualGB $estado $letra
    $previo = 0
    foreach ($a in $estado.Archivos) {
        if ($a.MaxMB -gt 0 -and ($letra -eq $letraSistema -or $a.Name -notlike "$letraSistema*")) {
            $previo += [math]::Round($a.MaxMB / 1024)
        }
    }
    $principal = [math]::Max($tamanoGB, [math]::Max($actual, $previo))
    if ($letra -eq $letraSistema) {
        return [pscustomobject]@{ Automatica = $false; Archivos = @(
            [pscustomobject]@{ Name = "$($letra):\pagefile.sys"; InitialMB = $principal * 1024; MaxMB = $principal * 1024 }) }
    }
    $libreC = [math]::Floor((Get-Volume -DriveLetter $letraSistema).SizeRemaining / 1GB) + (Get-TamanoActualGB $estado $letraSistema)
    $chico = if ($libreC -ge 40) { 8 } else { 4 }
    return [pscustomobject]@{ Automatica = $false; Archivos = @(
        [pscustomobject]@{ Name = "$($letraSistema):\pagefile.sys"; InitialMB = $chico * 1024; MaxMB = $chico * 1024 }
        [pscustomobject]@{ Name = "$($letra):\pagefile.sys"; InitialMB = $principal * 1024; MaxMB = $principal * 1024 }) }
}

function Test-MismaPaginacion($a, $b) {
    return (Format-EstadoPaginacion $a) -eq (Format-EstadoPaginacion $b)
}

function Set-ConfigPaginacion($config) {
    $cs = Get-CimInstance Win32_ComputerSystem
    if ($config.Automatica) {
        Get-CimInstance Win32_PageFileSetting | Remove-CimInstance
        Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $true } | Out-Null
        return
    }
    Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false } | Out-Null
    Get-CimInstance Win32_PageFileSetting | Remove-CimInstance
    foreach ($a in @($config.Archivos)) {
        if (-not $a) { continue }
        $nombre = $a.Name
        New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = $nombre } -ErrorAction Stop | Out-Null
        $inst = Get-CimInstance Win32_PageFileSetting | Where-Object { $_.Name -eq $nombre }
        Set-CimInstance -InputObject $inst -Property @{ InitialSize = [uint32]$a.InitialMB; MaximumSize = [uint32]$a.MaxMB } -ErrorAction Stop | Out-Null
    }
}

# Muestra la explicacion y la tabla de discos. Devuelve el disco recomendado (o $null).
function Show-DiscosPaginacion($discos, $estado, [int] $ramGB, [int] $tamanoGB) {
    Write-Host $script:TextoPaginacion -ForegroundColor Gray
    Write-Host ("  Tu RAM: {0} GB  ->  tamano recomendado para juegos pesados: {1} GB" -f $ramGB, $tamanoGB)
    Write-Host ("  Configuracion actual: {0}`n" -f (Format-EstadoPaginacion $estado))
    $recomendado = $discos | Where-Object Apto | Select-Object -First 1
    Write-Host ('   #  Disco  {0,-14} {1,-15} {2,9}  Estado' -f 'Nombre', 'Tipo', 'Libre')
    $i = 0
    foreach ($d in $discos) {
        $i++
        $estadoTxt = if ($d -eq $recomendado) { "RECOMENDADO - $($d.Motivo)" }
                     elseif ($d.Apto) { "Apto - $($d.Motivo)" } else { "No apto - $($d.Motivo)" }
        $color = if ($d -eq $recomendado) { 'Green' } elseif ($d.Apto) { 'White' } else { 'DarkGray' }
        $etq = if ($d.Etiqueta) { $d.Etiqueta } else { '-' }
        if ($etq.Length -gt 14) { $etq = $etq.Substring(0, 14) }
        Write-Host ('  {0,2}  {1,-5}  {2,-14} {3,-15} {4,6} GB  {5}' -f $i, $d.Letra, $etq, $d.Tipo, $d.LibreGB, $estadoTxt) -ForegroundColor $color
    }
    return $recomendado
}
