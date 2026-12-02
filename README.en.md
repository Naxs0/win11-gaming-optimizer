# Win11 Gaming Optimizer

**A Windows 11 gaming optimizer that doesn't break your Windows.**
Safe, transparent and 100% reversible. Built with heavy games like Star Citizen in mind, but it works for any game.

Made by **[Naxs0](https://github.com/Naxs0)** with the help of AI (Claude, by Anthropic).

[Versión en español](README.md)

> The script output is in Spanish; the file names map as follows: `Verificar` = Check, `Simular` = Simulate (dry run), `Optimizar` = Optimize, `Revertir` = Revert.

## Why another optimizer?

Many "optimizers" disable Windows Defender or Windows Update, apply tweaks with no evidence behind them, and can't be undone. This one does the opposite:

- 🛡️ **Never touches** Windows Defender, the firewall, activation, Windows Update, the Microsoft Store, Xbox/Game Bar, Edge/WebView2 or anti-cheats (Easy Anti-Cheat, BattlEye, Vanguard).
- ↩️ **Everything is reversible.** Before changing anything it saves an exact backup of every value and creates a restore point. `Revertir.cmd` puts your PC back the way it was.
- 👀 **See what it will do first.** `Simular.cmd` lists every change without applying any of them.
- 📖 **Open, readable code**: 2 commented PowerShell scripts, with no executables and no downloads.
- ✅ **Tested automatically**: on every change, GitHub Actions runs *simulate → optimize → revert* on a clean Windows machine and checks that everything goes back to its original state.
- 🎯 **No magic promises.** You won't gain +50% FPS. Realistically you can expect +3–10%, **steadier frametimes** (less stutter) and 1–2 GB less RAM in use.

## What it does

| Area | Change |
|---|---|
| **Gaming** | Game Mode on · high CPU, GPU and disk priority for games (MMCSS) · hardware GPU scheduling · background recording (Game DVR) off · mouse acceleration off |
| **No interruptions** | Holding Shift, pressing it 5 times or holding Num Lock no longer pops accessibility dialogs mid-game (only the hotkey bit is cleared; your other settings stay) · "End task" on right-click in the taskbar |
| **No forced installs** | No companion apps or ads when plugging in devices · the PC vendor can't run programs from the BIOS at boot (WPBT) · activity history off |
| **Power** | "Ultimate Performance" plan · hibernation and fast startup off |
| **Apps** | Removes Copilot, Teams, Clipchamp, News, Weather, Solitaire, To Do, new Outlook, Maps, Widgets, etc. ([full list](src/Config.psd1)) |
| **Services** | Disables telemetry, fax, maps, retail demo, remote registry, parental controls, Insider… (11 services) |
| **Privacy** | Minimum telemetry · no ads or suggestions · Recall off · no Bing in search · telemetry tasks off |
| **Background** | Store apps don't run in the background · updates don't share bandwidth over P2P |
| **Page file** | Detects your drives and lets you **choose where virtual memory goes**, with an explanation and a recommendation. Only SSDs with enough free space can be picked; HDDs and USB/external drives are shown but blocked. A small file always stays on C: for crash dumps, and an existing page file is never shrunk. Turns it back on if it was disabled |

## Usage

1. Download the project: green **Code → Download ZIP** button. Unzip it.
2. Double-click the file you need:

| File | What it does |
|---|---|
| `Verificar.cmd` | Shows the current state: Defender, activation, RAM, page file, power plan… **Changes nothing.** |
| `Simular.cmd` | Shows **everything it would change**, without applying it. |
| `Optimizar.cmd` | Applies the optimization (asks for admin rights and confirmation). |
| `Revertir.cmd` | Undoes everything. |

3. **Restart your PC** after optimizing or reverting.

> Windows may show *"Windows protected your PC"* (SmartScreen) because downloaded scripts aren't signed.
> This is expected: click *More info → Run anyway*, or review the code in [`src/`](src) first.

### Advanced options
Run these in **PowerShell as administrator**, from the project folder:

```powershell
# Exclude game folders from Defender's real-time scanning (faster loading).
# Defender keeps protecting everything else.
.\Optimizar.cmd -ExcluirCarpetaJuegos "C:\Program Files\Roberts Space Industries","D:\SteamLibrary"

# Page file without the menu: pick the drive, or let the app choose the best one
.\Optimizar.cmd -PaginacionDisco F:
.\Optimizar.cmd -PaginacionAuto
# Custom size (by default it's based on your RAM)
.\Optimizar.cmd -PaginacionDisco F: -PaginacionGB 32

# Turn off Memory Integrity (VBS/HVCI): a bit more performance when your CPU is the bottleneck,
# at the cost of less kernel protection. Reversible.
.\Optimizar.cmd -DesactivarVBS
```

## Measure before and after (with real data)

`Medir.cmd` (Measure) uses Intel's official open-source **PresentMon** to record every frame. `Informe.cmd` (Report) then builds a before/after report: average FPS, 1% and 0.1% lows, stutter, a frametime chart, idle RAM, and whether you're CPU- or GPU-bound.
The **verdict is computed, never hand-written**. It only reports an improvement when the difference is larger than the normal run-to-run variation, otherwise it says "no significant difference". It also reports regressions. Process:
`Revertir` → reboot → measure (3 × 60 s runs, same spot) → `Optimizar` → reboot → measure again → `Informe`.

## FAQ

**Can I get banned?** No. It doesn't touch any game or anti-cheat: it only configures Windows using options Windows itself provides.

**Can I run it more than once?** Yes. It's idempotent and keeps the **original** backup, so reverting always returns to the state before the first run.

**How do I get a removed app back?** Install it from the Microsoft Store.

**Does it work on Windows 10?** It's designed and tested for Windows 11. Most tweaks work on Windows 10, but that isn't guaranteed.

## Customizing
Edit [`src/Config.psd1`](src/Config.psd1) to change which apps, services or tasks are touched.
Anything listed in `AppsProtegidas` (protected apps) or `ServiciosProtegidos` (protected services) is **never** modified, even if you add it to another list.

## Support the project
If it helped you, you can buy me a coffee on **[Ko-fi](https://ko-fi.com/naxs0)** ☕. Totally optional: the tool is and will stay free.

## License
[MIT](LICENSE). Use at your own risk. Everything is reversible, but read the code and run `Simular.cmd` before applying.
