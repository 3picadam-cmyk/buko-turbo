<div align="center">

<img src="assets/buko.ico" width="96" alt="BUKO Turbo icon">

# BUKO Turbo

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
| Power | High performance plan | Your previous plan |
| Windows settings | Game Mode on; background recording, notifications, transparency and Store background apps off | Previous values |
| Services (admin) | Pauses SysMain, Search, telemetry, update, delivery and a few more | Starts them again |
| Scheduler (admin) | `SystemResponsiveness`, Games task priority, power throttling off | Previous values |
| GPU (optional, NVIDIA) | Mild power limit and clock offsets through NVML | Previous values |

Also: live CPU / GPU / RAM, a top-right **FPS overlay** (FPS, 1% low, frame time, clocks,
temperature, power), a **turbo off vs on FPS comparison** per game, automatic mode when a game
starts, tray icon, rebindable hotkeys (F10 boost, F11 restore, F12 overlay).

**Six languages:** Türkçe, English, Deutsch, Español, Français, Русский.

## Download and run

1. Get `BUKO-Turbo.zip` from the [latest release](../../releases/latest).
2. Extract the whole zip to a folder.
3. Run `BUKO Turbo.exe`.

Nothing is installed. Admin permission is asked only for the FPS overlay, services and GPU steps.

### "Windows protected your PC"

The executable is **not code-signed** (this is a free project without a paid certificate), so
SmartScreen may warn about an unknown publisher. You do not have to take our word for it:

- Every release is built in public by [GitHub Actions](.github/workflows/release.yml) from this source.
- Verify that your download came from that build:
  `gh attestation verify BUKO-Turbo.zip --repo 3picadam-cmyk/buko-turbo`
- Compare the checksum with `SHA256.txt` in the release.
- Or read the scripts and build it yourself: `powershell -ExecutionPolicy Bypass -File build.ps1`

## Anti-cheat

BUKO Turbo is not a cheat and is built to stay away from games:

- **No injection, no hooks, no driver of its own, no reading or writing of game memory.**
- FPS comes from [Intel PresentMon](https://github.com/GameTechDev/PresentMon) (signed by Intel),
  which listens to Windows' own ETW events from outside the game.
- The overlay is an ordinary click-through window.
- Process paths are read with `PROCESS_QUERY_LIMITED_INFORMATION` only.
- Common anti-cheat titles (CS2, VALORANT, League of Legends, Fortnite, Apex, PUBG and others) never
  get a priority change. Anti-cheat services (Vanguard, EAC, BattlEye, FACEIT) are never closed.

No third-party tool can **guarantee** how an anti-cheat vendor behaves, and we do not claim to.
If a game's rules forbid overlays or GPU tuning, keep them off.

## Honest expectations

This does not turn a slow PC into a fast one. Closing heavy background apps and turning off extra
screens can free RAM and VRAM and smooth out stutter; on an already clean system the gain is close
to zero. That is why the comparison is built in. In-game graphics settings are never touched.

## Known limits

- True exclusive fullscreen hides any non-injected overlay. Use borderless mode or place the overlay
  on a second screen.
- Screens and launchers are left alone while a game is running.
- Unsaved work in closed apps cannot be brought back.
- Developed on Windows 10 with an RTX 3080. Windows 11 paths are implemented but not yet tested:
  reports are welcome.
- Not yet verified with every anti-cheat title; see the note above.

## Project layout

```
app/        PowerShell + small C# sources (UI, engine, overlay, admin helper)
lang/       one JSON file per language
src/        launcher source
assets/     icon and screenshot
build.ps1   builds the exe, fetches PresentMon (pinned checksum) and zips
```

State lives in `%LOCALAPPDATA%\BukoTurbo`. Code comments are partly in Turkish.

## Credits

- [PresentMon](https://github.com/GameTechDev/PresentMon) by Intel (MIT), used for FPS.
- [winutil](https://github.com/ChrisTitusTech/winutil) and
  [Win11Debloat](https://github.com/Raphire/Win11Debloat) informed which services and settings are
  reasonable to pause.
- Built with the help of [Claude Code](https://claude.com/claude-code).

If it helped, a ⭐ is appreciated. MIT licensed.
