# Player-facing build for the release kit ("Build Psychic Detective.bat").
#
# The kit holds no game code. This script gets the RetroPorting toolchain
# (once), asks for YOUR three Psychic Detective disc images, then runs
# scripts\setup.ps1, which recompiles the game from Disc 1 and builds it on
# this PC. Discs 2-3 are recorded so the game can change discs.
#
#   powershell -ExecutionPolicy Bypass -File scripts\install.ps1 [-Cue "C:\...\Disc 1.cue","...Disc 2.cue",...]
#     -NoPause   do not wait for Enter at the end (unattended runs)
#     -RecompLauncher -Disc1 <cue> -Disc2 <cue> -Disc3 <cue>
#                RecompLauncher's setup step (recomplauncher.json "prepare"): no
#                window or questions, "progress <0-1> <text>" lines,
#                "wrong-input disc<N> <reason>" for a wrong disc, no shortcuts,
#                and "progress 1 Already built" when this kit was already built
#                from these discs.
#
# Environment:
#   PSXRECOMP_TOOLCHAIN_DIR  use this toolchain instead of finding or downloading one
#   JOBS                     build parallelism (setup.ps1 picks one per 4 GB of RAM)
[CmdletBinding()]
param(
    [Parameter(Position = 0)][string[]]$Cue,
    [switch]$NoPause,
    [switch]$RecompLauncher, [string]$Disc1, [string]$Disc2, [string]$Disc3
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"   # Invoke-WebRequest is very slow with the progress bar
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

# Pinned toolchain: RetroPorting cmake-clang-v1, the version this release was
# built and tested with.
$TcVersion = "1.0.14"
$TcUrl = "https://github.com/RetroPortingToolKit/RetroPorting-Toolchains/releases/download/v$TcVersion/cmake-clang-v1-windows-x64.zip"
$TcSha256 = "28da9742385e7ff875b3d9311e8ed89dbdc84f27b6ecba2bc0d0acc11f6d2b4d"
$TcSize = 209497009

if ($RecompLauncher) { $NoPause = $true }
# UTF-8 console: CMake writes its post-build.bat in UTF-8, which cmd.exe reads in
# the console's code page (the build fails in folders with accented letters
# otherwise), and RecompLauncher reads UTF-8.
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch { }
function Progress([double]$at, [string]$m) {
    if ($RecompLauncher) { [Console]::Out.WriteLine(("progress {0} {1}" -f $at.ToString("0.###", [Globalization.CultureInfo]::InvariantCulture), $m)) }
}
function Fail-Disc([int]$n, [string]$why) { [Console]::Out.WriteLine("wrong-input disc$n $why"); exit 3 }
function Step([string]$m) { Write-Host "== $m ==" -ForegroundColor Cyan }
function Fail([string]$m) {
    Write-Host "install: $m" -ForegroundColor Red
    if (-not $NoPause) { Read-Host "Press Enter to close" | Out-Null }
    exit 1
}

Write-Host ""
Write-Host "Psychic Detective Recompiled - build from your own discs" -ForegroundColor Yellow
Write-Host "This kit contains no game code or data. It needs your own Psychic Detective"
Write-Host "(USA) disc images, all three as .cue + .bin, and builds the game on this"
Write-Host "PC (a few minutes)."
Write-Host ""

# --- already built? (RecompLauncher) ----------------------------------------
# RecompLauncher runs this step again after every release it installs. The
# stamp says which kit and discs PsychicDetective\ was built from; it is
# removed before a build starts and written only when one ends.
$Play = Join-Path $Root "PsychicDetective"
$Stamp = Join-Path $Play "recomplauncher-build.txt"
if ($RecompLauncher) {
    Progress 0 "Checking the discs"
    $Cue = @($Disc1, $Disc2, $Disc3)
    $kitVer = Join-Path $Root "kit-version.txt"
    $ver = if (Test-Path -LiteralPath $kitVer) { (Get-Content -Raw -LiteralPath $kitVer).Trim() } else { "no kit-version.txt" }
    # The folder counts too: the build and the play folder hold full paths.
    $ver += "`nin $Root"
    $StampText = $ver
    for ($i = 0; $i -lt 3; $i++) {
        $c = $Cue[$i]
        if (-not $c -or $c -notmatch '\.cue$' -or -not (Test-Path -LiteralPath $c -PathType Leaf)) {
            Fail-Disc ($i + 1) "Pick the .cue file of Disc $($i + 1), with its .bin beside it."
        }
        $item = Get-Item -LiteralPath $c
        $Cue[$i] = $item.FullName
        $StampText += "`ndisc$($i + 1) $($item.FullName) $($item.Length) $($item.LastWriteTimeUtc.Ticks)"
    }
    if ((Test-Path -LiteralPath (Join-Path $Play "PsychicDetective_Recompiled.exe")) -and (Test-Path -LiteralPath $Stamp) -and
        ([IO.File]::ReadAllText($Stamp) -eq $StampText)) {
        Progress 1 "Already built"
        exit 0
    }
    if (Test-Path -LiteralPath $Stamp) { Remove-Item -LiteralPath $Stamp -Force }
    # The compiler cache would go to %LOCALAPPDATA%: keep it in the launcher's folder.
    $data = if ($env:RECOMPLAUNCHER_DATA) { $env:RECOMPLAUNCHER_DATA } else { Join-Path $Root "recompdata" }
    $env:CCACHE_DIR = Join-Path $data "cache\ccache"
    # Every file in a kit zip has the same date, so after an update Ninja would
    # not see which sources changed: build another kit version (or a moved folder) from
    # scratch. A build of this version that was stopped halfway carries on.
    $BuiltFrom = Join-Path $Root "build-release\kit-version.txt"
    if (-not (Test-Path -LiteralPath $BuiltFrom) -or [IO.File]::ReadAllText($BuiltFrom) -ne $ver) {
        foreach ($d in "build-release", "build-recompiler", "generated") {
            $p = Join-Path $Root $d
            if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force }
        }
        New-Item -ItemType Directory -Force (Split-Path -Parent $BuiltFrom) | Out-Null
        [IO.File]::WriteAllText($BuiltFrom, $ver)
    }
}

# --- file dates -----------------------------------------------------------
# A zip made in another time zone can unpack with dates in the future; CMake
# and Ninja then re-run configure forever ("Re-running CMake..."). Bring any
# such file back to now. Skips the downloaded toolchain and the build output.
Step "File dates"
$now = Get-Date
$future = @(Get-ChildItem -LiteralPath $Root -Recurse -File -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -gt $now -and $_.FullName.Substring($Root.Length) -notmatch '^\\(toolchain|build-release|build-recompiler|PsychicDetective)\\' })
foreach ($f in $future) { try { $f.LastWriteTime = $now } catch { } }
Write-Host "  $($future.Count) file(s) had future dates"

# --- toolchain ------------------------------------------------------------
Progress 0.02 "Getting the build tools (about 200 MB the first time)"
Step "Toolchain"
function Test-Toolchain([string]$d) { $d -and (Test-Path "$d\bin\cmake.exe") -and (Test-Path "$d\python\python.exe") }
$tc = $null
foreach ($cand in @($env:PSXRECOMP_TOOLCHAIN_DIR, (Join-Path $Root "toolchain"), "$env:USERPROFILE\retcomm-toolchain")) {
    if (Test-Toolchain $cand) { $tc = $cand; break }
}
if ($tc) {
    Write-Host "  using $tc"
} else {
    $tc = Join-Path $Root "toolchain"
    $zip = Join-Path $Root "toolchain-download.zip"
    Write-Host "  downloading cmake-clang-v1 $TcVersion ($([math]::Round($TcSize / 1MB)) MB)..."
    Write-Host "  from $TcUrl"
    try {
        # curl.exe ships with Windows 10 1803+ and shows progress; fall back to Invoke-WebRequest.
        if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
            & curl.exe -L --fail --retry 3 -o $zip $TcUrl
            if ($LASTEXITCODE -ne 0) { throw "curl exited $LASTEXITCODE" }
        } else {
            Invoke-WebRequest -Uri $TcUrl -OutFile $zip -UseBasicParsing
        }
    } catch { Fail "toolchain download failed: $_" }
    Write-Host "  checking SHA-256..."
    $h = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower()
    if ($h -ne $TcSha256) { Remove-Item $zip -Force; Fail "toolchain download is corrupt (SHA-256 $h). Run again." }
    Write-Host "  unpacking..."
    Progress 0.1 "Unpacking the build tools"
    $tmp = Join-Path $Root "toolchain-unpack"
    if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
    Expand-Archive -LiteralPath $zip -DestinationPath $tmp
    # The zip holds either the toolchain itself or one top-level folder.
    $inner = $tmp
    $kids = @(Get-ChildItem $tmp)
    if ($kids.Count -eq 1 -and $kids[0].PSIsContainer) { $inner = $kids[0].FullName }
    if (Test-Path $tc) { Remove-Item -Recurse -Force $tc }
    Move-Item $inner $tc
    if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
    Remove-Item $zip -Force
    if (-not (Test-Toolchain $tc)) { Fail "toolchain unpacked to $tc but cmake.exe / python.exe are missing" }
    Write-Host "  installed to $tc"
}
$env:PSXRECOMP_TOOLCHAIN_DIR = $tc

# --- discs ----------------------------------------------------------------
# One picker for all three .cue files; their order does not matter (setup.ps1
# recognises each disc by its data track).
Step "Discs"
if (-not $Cue -or $Cue.Count -eq 0) {
    $remembered = Join-Path $Root "disc.cfg"
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = "Choose all three Psychic Detective disc images (.cue): hold Ctrl and click each"
    $dlg.Filter = "CUE sheet (*.cue)|*.cue"
    $dlg.Multiselect = $true
    if (Test-Path $remembered) {
        $prev = (Get-Content $remembered -TotalCount 1).Trim()
        if ($prev -and (Test-Path -LiteralPath $prev)) { $dlg.InitialDirectory = Split-Path -Parent $prev }
    }
    if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { Fail "no disc image chosen" }
    $Cue = @($dlg.FileNames)
}
foreach ($c in $Cue) { Write-Host "  $c" }
if ($Cue.Count -gt 3) { Fail "choose at most three .cue files (one per disc)" }
if ($Cue.Count -lt 3) {
    Write-Host "  Only $($Cue.Count) of 3 discs chosen. The game will stop at the first disc change" -ForegroundColor Yellow
    Write-Host "  it cannot make." -ForegroundColor Yellow
    if (-not $NoPause) {
        $ans = Read-Host "  Continue anyway? [y/N]"
        if ($ans -notmatch '^\s*[yY]') { Fail "run the build again and choose all three .cue files" }
    }
}

# --- recompile and build ------------------------------------------------
if ($RecompLauncher) {
    # setup.ps1's steps and Ninja's "[12/345]" counts, as RecompLauncher's progress.
    $from = 0.15; $to = 0.3; $what = "Building the recompiler"
    Progress $from $what
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup.ps1") @Cue | ForEach-Object {
        $line = "$_"
        $line
        if ($line -match '^== (.+) ==$') {
            $new = switch -Regex ($Matches[1]) {
                '^Identify'  { @(0.3, 0.35, "Checking the discs") }
                '^Recompile' { @(0.35, 0.4, "Recompiling the game") }
                '^Build'     { @(0.4, 0.95, "Building the game") }
            }
            if ($new -and $new[2] -ne $what) { $from, $to, $what = $new; Progress $from $what }
        } elseif ($line -match '^\[(\d+)/(\d+)\]' -and [int]$Matches[2] -gt 0) {
            Progress ($from + ($to - $from) * [int]$Matches[1] / [int]$Matches[2]) $what
        }
    }
    if ($LASTEXITCODE -ge 11 -and $LASTEXITCODE -le 13) {
        $n = $LASTEXITCODE - 10
        Fail-Disc $n "This is not a good copy of Psychic Detective (USA) Disc $n, or its .bin is missing."
    }
} else {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup.ps1") @Cue
}
if ($LASTEXITCODE -ne 0) { Fail "the build stopped (see the messages above)" }

# --- tidy play folder -----------------------------------------------------
# Only what the game needs, away from build-release's clutter. Rerunning keeps
# the player's settings there.
Step "Play folder"
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "make_play_folder.ps1") -Dest $Play
if ($LASTEXITCODE -ne 0) { Fail "could not make the PsychicDetective play folder" }
if ($RecompLauncher) {
    # RecompLauncher starts the game itself and says where memory cards go.
    [IO.File]::WriteAllText($Stamp, $StampText)
    Progress 1 "Psychic Detective is built"
    exit 0
}

# --- shortcuts to the game ------------------------------------------------
# The exe finds its discs (disc.cfg, disc\) and game.toml beside itself. The
# shortcut adds where memory cards live: %APPDATA%\psychic-detective-recomp
# (standard 128 KB .mcd images that emulators can read), the same as
# PsychicDetective.ps1.
Step "Shortcuts"
$exe = Get-ChildItem -Path (Join-Path $Root "PsychicDetective") -Filter "*_Recompiled.exe" -File | Select-Object -First 1
if (-not $exe) { Fail "PsychicDetective_Recompiled.exe not found in the PsychicDetective play folder" }
$cards = Join-Path $env:APPDATA "psychic-detective-recomp"
New-Item -ItemType Directory -Force $cards | Out-Null
function New-GameShortcut([string]$lnkPath) {
    # Shell.Application, not WScript.Shell: that one fails on letters outside the
    # PC's own code page. It fills in an existing (here empty) .lnk file.
    [IO.File]::WriteAllBytes($lnkPath, [byte[]]@())
    $dir = (New-Object -ComObject Shell.Application).NameSpace([string](Split-Path -Parent $lnkPath))
    $l = $dir.ParseName([string](Split-Path -Leaf $lnkPath)).GetLink
    $l.Path = $exe.FullName
    $l.Arguments = "--memcard-dir `"$cards`""
    $l.WorkingDirectory = $exe.DirectoryName
    $l.SetIconLocation($exe.FullName, 0)
    $l.Description = "Psychic Detective Recompiled"
    $l.Save($lnkPath)
    Write-Host "  $lnkPath"
}
New-GameShortcut (Join-Path $Root "Psychic Detective.lnk")
if (-not $NoPause) {
    $ans = Read-Host "  Add a Psychic Detective shortcut to your desktop too? [Y/n]"
    if ($ans -notmatch '^\s*[nN]') {
        New-GameShortcut (Join-Path ([Environment]::GetFolderPath("Desktop")) "Psychic Detective.lnk")
    }
}

Write-Host ""
Write-Host "Psychic Detective is built. Start it with the 'Psychic Detective' shortcut." -ForegroundColor Green
Write-Host "Your memory cards are in $cards." -ForegroundColor Green
if (-not $NoPause) { Read-Host "Press Enter to close" | Out-Null }
