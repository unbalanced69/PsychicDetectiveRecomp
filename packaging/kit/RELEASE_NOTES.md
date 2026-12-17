**Windows 10/11 x64 build kit.** It contains no game code or data: it builds Psychic Detective from your own disc images.

1. Download `PsychicDetective-@VERSION@-Windows-x64-kit.zip` and unzip it to a short path (for example `C:\Games\PsychicDetective`).
2. Double-click **Build Psychic Detective.bat** and choose all three `.cue` files of *Psychic Detective* (USA, SLUS-00165..00167) in one go (hold Ctrl). The first build downloads the build tools (about 200 MB) and takes a few minutes.
3. Start the game with the **Psychic Detective** shortcut (kit folder, or desktop if you said yes). It opens `PsychicDetective\PsychicDetective_Recompiled.exe`: a tidy folder with just the game and your settings. Memory cards go to `%APPDATA%\psychic-detective-recomp`.

Or let [RecompLauncher](https://recomplauncher.com/game/psychicdetectiverecomp) do all of that (Windows only).

**New in 0.1.2**

- Building by double-click also works in folders with accented or non-English letters (for example `C:\Users\José`). 0.1.1 fixed this only for RecompLauncher.

Git and other installs are not needed. Updating: see `START_HERE.txt` to keep your settings.
