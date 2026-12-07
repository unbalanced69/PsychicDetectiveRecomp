# Launch the recompiled game. Extra arguments pass through to the runtime
# (e.g. --no-launcher, --renderer software, --headless).
#
#   PD_DISC         disc image (.cue) to start from; default: Disc 1 as scripts\setup.ps1 recorded it
#   PD_MEMCARD_DIR  memory card folder; default %APPDATA%\psychic-detective-recomp
#                     (standard 128 KB raw .mcd images, readable by emulators)
#   BUILD_DIR         build directory (default build-release)
$ErrorActionPreference = "Stop"
$Root = $PSScriptRoot
$BuildDir = if ($env:BUILD_DIR) { $env:BUILD_DIR } else { Join-Path $Root "build-release" }
$exe = Get-ChildItem -Path $BuildDir -Filter "PsychicDetective*.exe" -File -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $exe) { Write-Error "No build found in $BuildDir. Run scripts\setup.ps1 <your Disc 1 .cue> [<Disc 2 .cue> <Disc 3 .cue>] first."; exit 1 }

$disc = $env:PD_DISC
if (-not $disc) {
    $cfg = Join-Path $exe.DirectoryName "disc.cfg"
    if (Test-Path $cfg) { $disc = (Get-Content $cfg -TotalCount 1).Trim() }
}
$cards = if ($env:PD_MEMCARD_DIR) { $env:PD_MEMCARD_DIR } else { Join-Path $env:APPDATA "psychic-detective-recomp" }
New-Item -ItemType Directory -Force $cards | Out-Null

$argv = @("--game", (Join-Path $exe.DirectoryName "game.toml"), "--memcard-dir", $cards)
if ($disc) { $argv += @("--disc", $disc) }
# GUI-subsystem exe: '&' would return immediately, so wait explicitly.
$p = Start-Process -FilePath $exe.FullName -ArgumentList (($argv + $args) | ForEach-Object { "`"$_`"" }) -WorkingDirectory $exe.DirectoryName -PassThru -Wait
exit $p.ExitCode
