# Win11 Gaming Optimizer

**Optimizador de Windows 11 para juegos que no rompe tu Windows.**
Seguro, transparente y 100 % reversible. Pensado para juegos pesados como Star Citizen, pero sirve para cualquiera.

Hecho por **[Naxs0](https://github.com/Naxs0)** con ayuda de IA (Claude, de Anthropic).

[English version](README.en.md) · [![Pruebas](https://github.com/Naxs0/win11-gaming-optimizer/actions/workflows/pruebas.yml/badge.svg)](https://github.com/Naxs0/win11-gaming-optimizer/actions/workflows/pruebas.yml)

---

## ¿Por qué otro optimizador?

Muchos "optimizadores" desactivan Windows Defender o Windows Update, aplican tweaks sin evidencia y no se pueden deshacer.
Este hace lo contrario:

- 🛡️ **Nunca toca** Windows Defender, el firewall, la activación, Windows Update, la Microsoft Store, Xbox/Game Bar, Edge/WebView2 ni los anticheats (Easy Anti-Cheat, BattlEye, Vanguard).
- ↩️ **Todo es reversible.** Antes de cambiar nada guarda un respaldo exacto de cada valor y crea un punto de restauración. `Revertir.cmd` deja tu PC como estaba.
- 👀 **Puedes ver qué va a hacer antes.** `Simular.cmd` lista cada cambio sin aplicar ninguno.
- 📖 **Código abierto y legible**: son 2 scripts de PowerShell comentados en español, sin ejecutables ni descargas.
- ✅ **Probado automáticamente**: en cada cambio, GitHub Actions ejecuta *simular → optimizar → revertir* en una máquina Windows limpia y comprueba que todo vuelva exactamente a su estado original.
- 🎯 **Sin promesas mágicas.** No vas a ganar +50 % de FPS. Lo realista es entre +3 % y +10 %, **frametimes más estables** (menos tirones) y entre 1 y 2 GB menos de RAM usada.

## Qué hace

| Área | Cambio |
|---|---|
| **Juegos** | Game Mode ON · prioridad alta de CPU, GPU y disco para juegos (MMCSS) · GPU scheduling por hardware · grabación en segundo plano (Game DVR) OFF · ratón sin aceleración |
| **Sin interrupciones** | Mantener Shift o pulsarlo 5 veces (o mantener Bloq Num) ya no abre ventanas de accesibilidad en pleno juego. Solo se apaga el atajo y se respeta el resto de tu configuración · opción **"Finalizar tarea"** al hacer clic derecho en la barra de tareas, para cerrar un juego congelado |
| **Energía** | Plan "Máximo rendimiento" · hibernación e inicio rápido OFF |
| **Apps** | Quita Copilot, Teams, Clipchamp, Noticias, Clima, Solitario, To Do, Outlook nuevo, Mapas, Widgets, etc. ([lista completa](src/Config.psd1)) |
| **Servicios** | Desactiva telemetría, fax, mapas, modo demo, registro remoto, control parental, Insider… (11 servicios) |
| **Privacidad** | Telemetría al mínimo · sin anuncios ni sugerencias · Recall OFF · búsqueda sin Bing · tareas de telemetría OFF · historial de actividad OFF |
| **Sin instalaciones forzadas** | No se instalan apps "acompañantes" ni publicidad al conectar un dispositivo · el fabricante del PC no puede ejecutar programas desde la BIOS al arrancar (WPBT) |
| **Segundo plano** | Las apps de la Tienda no se ejecutan en segundo plano · las actualizaciones no comparten ancho de banda P2P |
| **Paginación** | Detecta tus discos y te deja **elegir dónde poner la memoria virtual**, con explicación y una recomendación. Si estaba desactivada, la reactiva (sin ella muchos juegos crashean) |

## Archivo de paginación: elige el disco

Cuando la RAM se llena, Windows usa parte del disco como "RAM de reserva" (memoria virtual).
En juegos pesados como Star Citizen esto importa mucho: si esa reserva es chica o el disco se queda sin espacio, el juego se cierra de golpe.

Al optimizar, la app revisa tus discos, te explica qué conviene y te deja elegir:

```
  Tu RAM: 32 GB  ->  tamaño recomendado para juegos pesados: 24 GB
  Configuración actual: C: 8 GB

   #  Disco  Nombre    Tipo        Libre   Estado
   1  F:     Juegos    SSD NVMe   443 GB   RECOMENDADO - otro disco, rápido y con espacio
   2  G:     Datos     SSD NVMe   207 GB   Apto - otra partición del MISMO SSD que Windows (ayuda poco)
   3  C:     Windows   SSD NVMe   103 GB   Apto - es el disco de Windows
   4  H:     Backup    HDD        900 GB   No apto - disco mecánico: mucho más lento que un SSD
   5  E:     USB       Externo     60 GB   No apto - disco USB/externo: si se desconecta, Windows puede colgarse

  Con la opción recomendada quedaría: C: 8 GB + F: 24 GB
  Escribe el número del disco, Enter = recomendado, 0 = no cambiar nada
```

Reglas de seguridad:
- **Solo SSD.** Los discos mecánicos (HDD) y los USB o externos aparecen, pero no se pueden elegir.
- **Revisa el espacio**: el disco necesita el tamaño del archivo más un margen libre (mínimo 15 GB o el 10 % del disco).
- **Deja siempre un archivo pequeño en C:** (4 a 8 GB) para que Windows pueda guardar información si hay un error grave.
- **Nunca achica** la paginación que ya tenías.
- Se ve antes con `Simular.cmd` y se deshace con `Revertir.cmd`. Los cambios se aplican al reiniciar.

## Uso

1. Descarga el proyecto: botón verde **Code → Download ZIP**. Descomprímelo.
2. Doble clic en el archivo que necesites:

| Archivo | Qué hace |
|---|---|
| `Verificar.cmd` | Muestra el estado: Defender, activación, RAM, paginación, plan de energía… **No cambia nada.** |
| `Simular.cmd` | Muestra **todo lo que cambiaría**, sin aplicarlo. |
| `Optimizar.cmd` | Aplica la optimización (pide permisos de administrador y confirmación). |
| `Revertir.cmd` | Deshace todo. |

3. **Reinicia el PC** después de optimizar o revertir.

> Windows puede mostrar *"Windows protegió su PC"* (SmartScreen) porque los scripts descargados no están firmados.
> Es normal: haz clic en *Más información → Ejecutar de todas formas*, o revisa antes el código en [`src/`](src).

### Opciones avanzadas
En **PowerShell como administrador**, dentro de la carpeta del proyecto:

```powershell
# Excluir carpetas de juegos del análisis en tiempo real de Defender (mejora tiempos de carga).
# Defender sigue protegiendo todo lo demás.
.\Optimizar.cmd -ExcluirCarpetaJuegos "C:\Program Files\Roberts Space Industries","D:\SteamLibrary"

# Paginación sin menú: elegir el disco directamente, o que la app elija el mejor sola
.\Optimizar.cmd -PaginacionDisco F:
.\Optimizar.cmd -PaginacionAuto
# Tamaño a mano (por defecto se calcula según tu RAM)
.\Optimizar.cmd -PaginacionDisco F: -PaginacionGB 32

# Desactivar la Integridad de memoria (VBS/HVCI): algo más de rendimiento si tu CPU es el límite,
# a cambio de menos protección del kernel. Reversible.
.\Optimizar.cmd -DesactivarVBS
```

## Medir antes y después (con datos reales)

¿Funciona de verdad en *tu* PC? Mídelo tú mismo. `Medir.cmd` usa **PresentMon**, la herramienta oficial y de código abierto de Intel con la que miden los sitios de reviews. Registra cada frame y genera un informe con **veredicto automático**.

1. **Antes:** `Revertir.cmd` (si ya optimizaste) → reinicia → `Medir.cmd`:
   - Opción **1**: sistema en reposo (RAM, procesos, CPU), sin programas abiertos.
   - Opción **2**: tres pasadas de 60 s jugando, **siempre en el mismo lugar y haciendo lo mismo**.
2. **Después:** `Optimizar.cmd` → reinicia → repite lo mismo con `Medir.cmd`.
3. `Informe.cmd` → se abre el informe: FPS promedio, 1 % low, 0.1 % low, tirones, gráfico del tiempo de cada frame, uso de RAM en reposo y si tu límite es la CPU o la GPU.

**El veredicto no se escribe a mano.** Solo dice "mejora" si la diferencia supera la variación normal entre tus propias pasadas; si no, dice "sin diferencia significativa". Si algo empeora, también lo dice. Hay [pruebas automáticas](tests/Metricas.ps1) que comprueban que no invente mejoras.

> PresentMon se descarga solo la primera vez (unos 1 MB, desde el GitHub oficial de Intel) y se verifica que esté firmado por Intel antes de usarlo.
> Por defecto mide `StarCitizen.exe`. Para otro juego: `Medir.cmd -Proceso "Cyberpunk2077.exe"`.

## Para Star Citizen
- Usa el renderer **Vulkan** en el juego.
- Excluye la carpeta del juego de Defender con `-ExcluirCarpetaJuegos`.
- **Nunca desactives el archivo de paginación.** Ponlo en un SSD con espacio, idealmente distinto al de Windows (la app te guía).
- En el panel de NVIDIA: *Tamaño de caché de sombreadores → Ilimitado*.
- Si tu GPU va sobrada y la CPU es el límite, **sube la calidad gráfica**: no pierdes FPS.

## Preguntas frecuentes

**¿Me pueden banear?** No. No toca ningún juego ni anticheat: solo configura Windows con opciones que el propio Windows ofrece.

**¿Puedo ejecutarlo más de una vez?** Sí. Es idempotente y conserva el respaldo **original**, así que revertir siempre vuelve al estado anterior a la primera ejecución.

**¿Y si quiero recuperar una app quitada?** Instálala desde la Microsoft Store.

**¿Dónde quedan los registros?** En `C:\ProgramData\Win11Gaming\`.

**¿Funciona en Windows 10?** Está pensado y probado para Windows 11. En Windows 10 la mayoría de los ajustes funcionan, pero no está garantizado.

## Personalizar
Edita [`src/Config.psd1`](src/Config.psd1) para cambiar qué apps, servicios o tareas se tocan.
Lo que está en `AppsProtegidas` y `ServiciosProtegidos` **nunca** se modifica, aunque lo agregues a otra lista.

## Contribuir
Los issues y PRs son bienvenidos. Cualquier ajuste nuevo debe cumplir tres reglas:
1. Ser **reversible**: quedar incluido en el respaldo.
2. Tener **una razón documentada**: nada de "tweaks mágicos".
3. **No reducir la seguridad** por defecto: lo que la reduzca va como opción explícita, igual que `-DesactivarVBS`.

## Apoyar el proyecto
Si te sirvió y quieres ayudar a que siga mejorando, puedes invitarme un café en **[Ko-fi](https://ko-fi.com/naxs0)** ☕. Es totalmente opcional: la herramienta es y seguirá siendo gratuita.

[![Apóyame en Ko-fi](https://img.shields.io/badge/Ko--fi-Ap%C3%B3yame-FF5E5B?logo=ko-fi&logoColor=white)](https://ko-fi.com/naxs0)

## Licencia
[MIT](LICENSE). Úsalo bajo tu responsabilidad. Aunque todo es reversible, revisa el código y usa `Simular.cmd` antes de aplicar.
