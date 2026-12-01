# Win11 Gaming Optimizer

**Optimizador de Windows 11 para juegos que no rompe tu Windows.**
Seguro, transparente y 100 % reversible. Pensado para juegos pesados como Star Citizen, pero sirve para cualquiera.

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
| **Energía** | Plan "Máximo rendimiento" · hibernación e inicio rápido OFF |
| **Apps** | Quita Copilot, Teams, Clipchamp, Noticias, Clima, Solitario, To Do, Outlook nuevo, Mapas, Widgets, etc. ([lista completa](src/Config.psd1)) |
| **Servicios** | Desactiva telemetría, fax, mapas, modo demo, registro remoto, control parental, Insider… (11 servicios) |
| **Privacidad** | Telemetría al mínimo · sin anuncios ni sugerencias · Recall OFF · búsqueda sin Bing · tareas de telemetría OFF |
| **Segundo plano** | Las apps de la Tienda no se ejecutan en segundo plano · las actualizaciones no comparten ancho de banda P2P |
| **Paginación** | Si estaba desactivada, la reactiva (sin ella muchos juegos crashean) |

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

# Archivo de paginación fijo (útil con 16 GB de RAM en juegos como Star Citizen)
.\Optimizar.cmd -PaginacionGB 32

# Desactivar la Integridad de memoria (VBS/HVCI): algo más de rendimiento si tu CPU es el límite,
# a cambio de menos protección del kernel. Reversible.
.\Optimizar.cmd -DesactivarVBS
```

## Para Star Citizen
- Usa el renderer **Vulkan** en el juego.
- Excluye la carpeta del juego de Defender con `-ExcluirCarpetaJuegos`.
- **Nunca desactives el archivo de paginación.** Con 16 GB de RAM usa `-PaginacionGB 32`.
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

## Licencia
[MIT](LICENSE). Úsalo bajo tu responsabilidad. Aunque todo es reversible, revisa el código y usa `Simular.cmd` antes de aplicar.
