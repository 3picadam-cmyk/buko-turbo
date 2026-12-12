<div align="center">

<img src="assets/banner.png" width="860" alt="BUKO Turbo">

**One button to prepare your Windows PC for gaming. One button to put everything back.**

[![Release](https://img.shields.io/github/v/release/3picadam-cmyk/buko-turbo?color=ff2d6f)](../../releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-2bf5c6)](LICENSE)
![Windows 10 and 11](https://img.shields.io/badge/Windows-10%20%7C%2011-7c6bff)
![No injection](https://img.shields.io/badge/game%20injection-none-ffc23d)

English · [Türkçe](README.tr.md)

<img src="assets/screenshot.png" width="860" alt="BUKO Turbo main window">

</div>

## Why another booster?

Most "game boosters" change things and forget about them. BUKO Turbo records every change **before**
it makes it, survives a restart or a closed window, and restores it with one click. It shows you
measured numbers instead of promises: if a difference is inside measurement noise, it says so.

## What it does

| Area | On boost | On restore |
|---|---|---|
| Background apps | Closes browsers, chat, sync and vendor helpers from a fixed list | Reopens the ones you had on screen |
| AI apps and WSL | Closes desktop AI apps and shuts WSL down (optional) | Restarts them |
| Screens | Turns off the monitors **you** pick | Restores the exact layout, even after a reboot |
| CPU | Temporary "BUKO Turbo" power plan: 100% minimum state, no core parking, aggressive boost | Your previous plan; the temporary one is deleted |
| Background processes | Windows efficiency mode and lower priority (the idea behind [EnergyStar](https://github.com/imbushuo/EnergyStar)) | Normal again |
| Refresh rate | Raises monitors that run below their maximum Hz | Previous rate |
| Graphics preference | Marks the running game "high performance GPU" (NVIDIA and AMD, next launch) | Entry removed |
| Windows settings | Game Mode on; background recording, notifications, transparency and Store background apps off | Previous values |
| Services (admin) | Pauses SysMain, Search, telemetry, update, delivery and a few more | Starts them again |
| Scheduler (admin) | `SystemResponsiveness`, Games task priority, power throttling off | Previous values |
| GPU (optional, NVIDIA) | Mild power limit and clock offsets through NVML | Previous values |

Also: live CPU / GPU / RAM, a top-right **FPS overlay** (FPS, 1% low, frame time, clocks,
temperature, power), a **turbo off vs on FPS comparison** per game, automatic mode when a game
starts, tray icon, rebindable hotkeys (F10 boost, F11 restore, F12 overlay).

**Internet speed test:** download, upload, ping, jitter, packet loss and **ping while the line is busy**,
with an animated gauge, a live graph, an online-gaming grade and a local history (no IP address stored).
It runs against Cloudflare's public speed servers; when those limit you, downloads move to OVH or Hetzner
test files and uploads to LibreSpeed servers. Whichever is used sees your IP address. It fills the line for about
25 seconds; a fast connection can use 1-2 GB of data. Results depend on the server and can differ from
other speed tests.

<div align="center"><img src="assets/screenshot-speed.png" width="860" alt="Speed test (sample data)"><br><sub>Sample data</sub></div>

**My system:** Windows, processor, graphics card and video memory, RAM sticks, motherboard and BIOS,
monitors, drives, network and audio devices on one screen, with a copy button. Serial numbers, user and
computer names and network addresses are left out, so it is safe to share.

<div align="center"><img src="assets/screenshot-specs.png" width="860" alt="My system (sample data)"><br><sub>Sample data</sub></div>

**PC analysis:** an animated, read-only check that runs on first start and from the footer button: Windows,
CPU, RAM and XMP, GPU driver age, screens, system disk, power plan, HAGS, VBS, Game Mode, background and
startup programs, temporary files, network, device problems, game launchers and anti-cheat services. It gives
a score, explains what is worth changing and offers matching settings. Boosting takes a short version of the
same look first.

<div align="center"><img src="assets/screenshot-analysis.png" width="860" alt="PC analysis (sample data)"><br><sub>Sample data</sub></div>

**Program settings (gear tab):** language, start with Windows, automatic update check, game summary, keep in
tray, desktop shortcut, temporary file cleanup (asks first, only files older than a day in your temp folder),
diagnostic report and data folder.

<div align="center"><img src="assets/screenshot-settings.png" width="860" alt="Program settings tab"></div>

**Pick what to close:** one row per program with select all / none.

**Extras:** an average / 1% low summary when a measured game closes.

**Screens without boosting:** turn the chosen monitors off and on from the Screens tab.

**Overlay your way:** an on/off button, four corners, any screen, three sizes, opacity, every line on or off,
or FPS only. An optional ping line (off by default) pings 1.1.1.1 every two seconds while it is shown.

**Six languages**, switched instantly from the settings (gear) tab: Türkçe, English, Deutsch, Español,
Français, Русский.

<div align="center"><img src="assets/screenshot-overlay.png" width="860" alt="Overlay settings"></div>

## Install

Get **`BUKO-Turbo-Setup.exe`** from the [latest release](../../releases/latest) and run it.
The wizard follows your Windows language, adds a desktop shortcut, and the app opens in the language
you installed it with.

<div align="center">
<img src="assets/setup-welcome.png" width="420" alt="Setup welcome page">
<img src="assets/setup-options.png" width="420" alt="Setup shortcut page">
</div>

Setup asks for administrator rights **once**. It installs to Program Files and registers an on-demand
task (`BukoTurboHelper`) so the FPS overlay and service steps start **without further permission
prompts**. Uninstalling removes the task.

**Updates:** the app checks GitHub for a newer release, shows a notification and an UPDATE button,
verifies the download against `SHA256.txt` and installs it without a wizard. Installed copies show one
Windows permission prompt per update; portable copies need none.

**Portable:** `BUKO-Turbo.zip` needs no installation: extract all of it and run `BUKO Turbo.exe`.
It asks for admin permission when the overlay or service steps need it.

### "Windows protected your PC"

The executable is **not code-signed** (this is a free project without a paid certificate), so
SmartScreen may warn about an unknown publisher. You do not have to take our word for it:

- Every release is built in public by [GitHub Actions](.github/workflows/release.yml) from this source.
- Verify that your download came from that build:
  `gh attestation verify BUKO-Turbo-Setup.exe --repo 3picadam-cmyk/buko-turbo`
- Compare the checksum with `SHA256.txt` in the release.
- Signing status and plan: [code signing policy](docs/CODE_SIGNING.md).
- Or read the scripts and build it yourself: `powershell -ExecutionPolicy Bypass -File build.ps1`

## Anti-cheat

BUKO Turbo is not a cheat and is built to stay away from games:

- **No injection, no hooks, no driver of its own, no reading or writing of game memory.**
- FPS comes from [Intel PresentMon](https://github.com/GameTechDev/PresentMon) (signed by Intel),
  which listens to Windows' own ETW events from outside the game.
- The overlay is an ordinary click-through window.
- Process paths are read with `PROCESS_QUERY_LIMITED_INFORMATION` only.
- Common anti-cheat titles (CS2, VALORANT, League of Legends, Fortnite, Apex, PUBG and others), and any game that
  ships an EasyAntiCheat / BattlEye folder, never get a priority change. Anti-cheat services (Vanguard, EAC, BattlEye, FACEIT) are never closed.

No third-party tool can **guarantee** how an anti-cheat vendor behaves, and we do not claim to.
If a game's rules forbid overlays or GPU tuning, keep them off.

## Honest expectations

This does not turn a slow PC into a fast one. Closing heavy background apps and turning off extra
screens can free RAM and VRAM and smooth out stutter; on an already clean system the gain is close
to zero. That is why the comparison is built in. In-game graphics settings are never touched.

## Frame generation (DLSS, FSR, AFMF)

- Driver-level frame generation (AMD AFMF, NVIDIA Smooth Motion): an extra **on-screen FPS** line
  appears when frames shown differ clearly from frames the game presents.
- In-game DLSS / FSR frame generation: the FPS shown is what Windows reports for the game. The overlay
  does not split it into "real" and "generated" frames, because that would need access to the game.
- Upscaling alone (DLSS / FSR quality modes) has no separate FPS; it is simply part of the frame rate.

## Known limits

- True exclusive fullscreen hides any non-injected overlay. Use borderless mode or place the overlay
  on a second screen.
- Screens and launchers are left alone while a game is running.
- Unsaved work in closed apps cannot be brought back.
- AMD and Intel GPUs use the Windows readings Task Manager uses (load, memory, temperature when the
  driver reports it); clocks, power and GPU tuning are NVIDIA only. **Not tested on AMD hardware.**
- Developed on Windows 10 with an RTX 3080. Windows 11 paths are implemented but not yet tested:
  reports are welcome.
- Not yet verified with every anti-cheat title; see the note above.

## Project layout

```
app/        PowerShell + small C# sources (UI, engine, overlay, admin helper)
lang/       one JSON file per language
src/        launcher source
assets/     icon, banner, screenshots
installer/  Inno Setup script and wizard art
build.ps1   builds exe, setup and zip (needs Inno Setup 6)
```

State lives in `%LOCALAPPDATA%\BukoTurbo`. Code comments are partly in Turkish.

## Credits

- [PresentMon](https://github.com/GameTechDev/PresentMon) by Intel (MIT), used for FPS.
- [winutil](https://github.com/ChrisTitusTech/winutil) and
  [Win11Debloat](https://github.com/Raphire/Win11Debloat) informed which services and settings are
  reasonable to pause.
- [Inno Setup](https://github.com/jrsoftware/issrc) builds the installer.
- Built with the help of [Claude Code](https://claude.com/claude-code).

If it helped, a ⭐ is appreciated. MIT licensed.
