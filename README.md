# Psychic Detective — Recompiled

A native PC build of *Psychic Detective* (PlayStation, USA, 1995, 3 discs,
SLUS-00165 to SLUS-00167; Colossal Pictures / Electronic Arts). The game's MIPS
executable is statically recompiled to C by
[psxrecomp](https://github.com/RetroPortingToolKit/psxrecomp) and linked
against a runtime that stands in for the console hardware. It is an ordinary
Windows program, not an emulator.

**This repository contains no game data.** No disc images, no extracted
executables, no BIOS, no recompiled code. You build everything from your own
copy of the game.

## Status

| Area | State |
| --- | --- |
| Boot, intro, Electronic Arts logo | works |
| Opening story: full-motion video in the psychic frame, character portraits | works (unattended runs) |
| Sound (movie audio) | plays |
| Interactive play (reading minds, choices) | not yet tested with scripted input |
| Memory card saves | not yet tested |
| Discs 2 and 3 | the build plays all three (same executable); reaching a disc change not yet tested |
| Long unattended soak | 100,000-frame run (see `work` notes) |
| Fullscreen | Alt+Enter / Ctrl+F |
| Platforms | Windows 10/11 x64 only so far |

All three discs carry the same executable (`SLUS_001.65` to `SLUS_001.67` are
byte-identical), so one build plays the whole set. The game streams its video
clips (`.MDC`), XA audio and pictures from the disc image at run time.

## Requirements (Windows 10/11 x64)

- Your own dump of *Psychic Detective (USA)*, all three discs as `.cue` +
  `.bin`. SHA-1 of each disc's data track:
  - Disc 1: `6bb69d1857da4a687ad520f5a444669082609133`
  - Disc 2: `9ed4cd9767d2351d1054b01d4311d34446c84ac2`
  - Disc 3: `4a1b1ee4c64f5bbfcde8dcc78c3109bc00d2f130`
- Git for Windows: `winget install Git.Git`
- The RetroPorting toolchain (clang, CMake, Ninja, Python, SDL3): download
  `cmake-clang-v1-windows-x64.zip` from
  [RetroPorting-Toolchains releases](https://github.com/RetroPortingToolKit/RetroPorting-Toolchains/releases)
  and unzip it to `%USERPROFILE%\retcomm-toolchain` (or set
  `PSXRECOMP_TOOLCHAIN_DIR`).
- Several GB of free disk and 8 GB+ RAM.

No BIOS dump is needed: the build uses the bundled open-source OpenBIOS.

## Build

```powershell
git clone --recurse-submodules <this repository>
cd PsychicDetectiveRecomp
powershell -ExecutionPolicy Bypass -File scripts\install-hooks.ps1
powershell -ExecutionPolicy Bypass -File scripts\setup.ps1 "D:\Games\Psychic Detective (USA) (Disc 1).cue" "D:\Games\Psychic Detective (USA) (Disc 2).cue" "D:\Games\Psychic Detective (USA) (Disc 3).cue"
```

`setup.ps1` builds the recompiler, checks your discs against the known
release, extracts the executable into `disc\` and checks its SHA-1,
recompiles it into `generated\`, builds the game into `build-release\`, and
records where your discs are so the game can stream from them and switch
discs. Discs 2 and 3 are optional at setup time; pass the discs in order. All
of those folders are gitignored.

| Variable | Effect |
| --- | --- |
| `JOBS` | build parallelism. Default: one job per 4 GB of RAM. Too many jobs runs out of memory, and the compiler then dies without a message. |
| `PD_SKIP_VERIFY=1` | skip the SHA-1 checks (other revisions; untested) |
| `PSXRECOMP_FRAMEWORK` | build against another psxrecomp checkout |
| `PSXRECOMP_TOOLCHAIN_DIR` | toolchain location |
| `BUILD_DIR` | build folder (default `build-release`) |

## Play

```powershell
.\PsychicDetective.ps1
```

The launcher window opens first (settings, controls, BIOS/disc check). Press
Play. Pass `--no-launcher` to go straight into the game.

| Variable | Effect |
| --- | --- |
| `PD_DISC` | disc image to start from (default: Disc 1 as `setup.ps1` recorded it) |
| `PD_MEMCARD_DIR` | memory card folder (default `%APPDATA%\psychic-detective-recomp`) |

## Controls

Keyboard (rebind in the launcher's Controls page or `build-release\keybinds.ini`):

| PlayStation | Key |
| --- | --- |
| D-pad | Arrow keys |
| Cross / Circle / Square / Triangle | X / S / Z / A |
| L1 / R1 / L2 / R2 | Q / W / E / R |
| Start / Select | Enter / Right Shift |

Gamepads are picked up through SDL's game-controller database (Xbox,
DualShock/DualSense, Switch Pro and others) and map by position.

## Saves

Memory cards are standard 128 KB raw images (`.mcd`), readable by emulators,
stored in `%APPDATA%\psychic-detective-recomp` unless `PD_MEMCARD_DIR` says
otherwise. They are created on first use.

## Options

Runtime command-line options (pass through `PsychicDetective.ps1`):

| Option | Effect |
| --- | --- |
| `--no-launcher` | skip the launcher |
| `--disc <cue>` | disc image |
| `--memcard-dir <dir>` | memory card folder |
| `--renderer software\|opengl\|vulkan` | renderer |
| `--capture-out <dir> --capture-every N --exit-at-frame N` | unattended run in a hidden window: write frames as PNG and exit |
| `--capture-wav <file>` | record the audio output |
| `--input-script <file>` | scripted input: lines of `<frame> BUTTON+BUTTON`, `-` releases |

`scripts\playthrough.ps1 -Out work\run1 -Frames 6000 [-InputScript <file>] [-Wav] [-DebugServer]`
wraps the capture options for debugging runs. `-DebugServer` opens the
runtime's TCP debug server on port 4395. The framework's environment
variables for tracing are listed in `psxrecomp\docs`.

Volume, internal resolution, filtering and similar settings live in the
launcher and persist in `settings.toml` beside the executable.

## Contributing

- Never commit game data. The pre-commit hook (`scripts\install-hooks.ps1`)
  refuses disc images, executables, saves, dumps, game files (`.MDC`, `.XA`,
  `.PSX`, `.RGB`, `.FNT`, `.TMD`, `.300`, ...), anything under `generated\`/
  `disc\`/`build*\`/`work\`, and any file over 2 MB.
- Never edit `generated\`. Fix the seed list (`seeds\ghidra_funcs.txt`),
  `game.toml`, or the framework, then regenerate.
- Framework fixes go to the psxrecomp submodule on branch
  `feature/psychic-detective-support`; commit and push them there first, then
  commit the new submodule pointer here.

## Legal

Not affiliated with or endorsed by Electronic Arts, Colossal Pictures or Sony
Interactive Entertainment. You must supply your own legally obtained copy of
the game. psxrecomp is licensed under PolyForm Noncommercial 1.0.0 (see
`psxrecomp\LICENSE` and `psxrecomp\PERMISSIONS.md`); this project is
noncommercial.
