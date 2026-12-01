# ============================================================================
#  Configuracion compartida - Win11 Gaming (orientado a Star Citizen)
#  Edita estas listas si quieres conservar o quitar algo mas.
#  Se usa tanto al crear la ISO (offline) como despues de instalar (online).
# ============================================================================
@{
    # Apps preinstaladas (paquetes Appx "provisionados") que se ELIMINAN.
    # Se compara por prefijo del nombre del paquete.
    AppsAEliminar = @(
        'Clipchamp.Clipchamp'
        'Microsoft.549981C3F5F10'            # Cortana
        'Microsoft.BingNews'
        'Microsoft.BingSearch'
        'Microsoft.BingWeather'
        'Microsoft.Copilot'
        'Microsoft.Windows.Copilot'
        'Microsoft.GetHelp'
        'Microsoft.Getstarted'               # Tips
        'Microsoft.MicrosoftOfficeHub'
        'Microsoft.MicrosoftSolitaireCollection'
        'Microsoft.MicrosoftStickyNotes'
        'Microsoft.OutlookForWindows'
        'Microsoft.People'
        'Microsoft.PowerAutomateDesktop'
        'Microsoft.Todos'
        'Microsoft.WindowsAlarms'
        'Microsoft.WindowsFeedbackHub'
        'Microsoft.WindowsMaps'
        'Microsoft.WindowsSoundRecorder'
        'Microsoft.YourPhone'                # Enlace movil
        'Microsoft.ZuneMusic'
        'Microsoft.ZuneVideo'
        'Microsoft.MicrosoftJournal'
        'Microsoft.Windows.DevHome'
        'Microsoft.Windows.Ai.Copilot.Provider'
        'MicrosoftCorporationII.MicrosoftFamily'
        'MicrosoftCorporationII.QuickAssist'
        'MicrosoftTeams'
        'MSTeams'
        'MicrosoftWindows.Client.WebExperience'  # Widgets
        'MicrosoftWindows.CrossDevice'
        'Microsoft.Office.OneNote'
        'Microsoft.SkypeApp'
        'Microsoft.MixedReality.Portal'
    )

    # NUNCA se tocan (por seguridad, aunque alguien las agregue arriba).
    AppsProtegidas = @(
        'Microsoft.SecHealthUI'              # Interfaz de Windows Defender / Seguridad
        'Microsoft.WindowsStore'             # Tienda (necesaria para algunas apps/drivers)
        'Microsoft.StorePurchaseApp'
        'Microsoft.DesktopAppInstaller'      # winget
        'Microsoft.VCLibs'
        'Microsoft.UI.Xaml'
        'Microsoft.NET.Native'
        'Microsoft.WindowsAppRuntime'
        'Microsoft.GamingApp'                # App Xbox (Game Pass)
        'Microsoft.XboxIdentityProvider'
        'Microsoft.XboxGamingOverlay'        # Game Bar
        'Microsoft.XboxGameOverlay'
        'Microsoft.XboxSpeechToTextOverlay'
        'Microsoft.Xbox.TCUI'
        'Microsoft.WindowsTerminal'
        'Microsoft.WindowsNotepad'
        'Microsoft.WindowsCalculator'
        'Microsoft.Windows.Photos'
        'Microsoft.ScreenSketch'             # Recortes
        'Microsoft.Paint'
        'Microsoft.HEIFImageExtension'
        'Microsoft.VP9VideoExtensions'
        'Microsoft.WebpImageExtension'
        'Microsoft.WebMediaExtensions'
        'Microsoft.AV1VideoExtension'
        'Microsoft.HEVCVideoExtension'
    )

    # Servicios que se DESACTIVAN (Start = 4) o pasan a MANUAL (Start = 3).
    # Ninguno es necesario para jugar, activar Windows, Defender o Windows Update.
    ServiciosDesactivar = @(
        'DiagTrack'          # Telemetria ("Experiencias del usuario conectado")
        'dmwappushservice'   # Enrutamiento de mensajes push de telemetria
        'MapsBroker'         # Mapas descargados
        'RetailDemo'         # Modo demo de tienda
        'Fax'
        'WMPNetworkSvc'      # Compartir red de Windows Media Player
        'RemoteRegistry'     # Registro remoto (tambien mejora seguridad)
        'WpcMonSvc'          # Control parental
        'PhoneSvc'           # Telefonia
        'wisvc'              # Windows Insider
        'diagnosticshub.standardcollector.service'
    )
    ServiciosManual = @(
        'lfsvc'              # Geolocalizacion
        'WerSvc'             # Informe de errores (solo arranca si hay un fallo)
        'TabletInputService' # Teclado tactil (arranca si hace falta)
        'SEMgrSvc'           # Pagos NFC
        'PcaSvc'             # Asistente de compatibilidad
    )

    # Servicios que JAMAS se modifican: Defender, activacion, updates, red, audio.
    ServiciosProtegidos = @(
        'WinDefend','WdNisSvc','SecurityHealthService','wscsvc','mpssvc','Sense',
        'sppsvc','ClipSVC','LicenseManager','wlidsvc',
        'wuauserv','UsoSvc','BITS','CryptSvc','TrustedInstaller','DoSvc',
        'Audiosrv','AudioEndpointBuilder','Dhcp','Dnscache','NlaSvc','nsi',
        'XblAuthManager','XblGameSave','XboxNetApiSvc','XboxGipSvc',
        'EasyAntiCheat','EasyAntiCheat_EOS','BEService','vgc'
    )

    # Tareas programadas de telemetria que se desactivan (post-instalacion).
    TareasDesactivar = @(
        '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'
        '\Microsoft\Windows\Application Experience\ProgramDataUpdater'
        '\Microsoft\Windows\Application Experience\StartupAppTask'
        '\Microsoft\Windows\Autochk\Proxy'
        '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator'
        '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'
        '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector'
        '\Microsoft\Windows\Feedback\Siuf\DmClient'
        '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'
        '\Microsoft\Windows\Windows Error Reporting\QueueReporting'
        '\Microsoft\Windows\Maps\MapsUpdateTask'
        '\Microsoft\Windows\Maps\MapsToastTask'
        '\Microsoft\Windows\CloudExperienceHost\CreateObjectTask'
    )
}
