# Ported from riusprime/deathventory@1d697803:scripts/export_windows.ps1. Changes: artifact names (game.*).
<#
.SYNOPSIS
    Exports Zero Depth for Windows x86-64 using Godot 4.8.

.DESCRIPTION
    Automates the export of the Windows Desktop preset, packages the executable
    and PCK into a clean distribution archive, and calculates SHA-256 hashes.

.PARAMETER OutputDir
    Target directory for the exported binaries and zip archive. Default: "build/windows".

.PARAMETER PresetName
    Name of the export preset in export_presets.cfg. Default: "Windows Desktop".

.PARAMETER ArchiveName
    Name of the output zip archive. Default: "game_windows_x86_64.zip".

.PARAMETER RecordShaders
    Run the GPU recording pass before exporting locally. Headless CI can reuse an existing build cache.

.PARAMETER Debug
    Export in debug mode instead of release mode.
#>
param(
    [string]$OutputDir = "build/windows",
    [string]$PresetName = "Windows Desktop",
    [string]$ArchiveName = "game_windows_x86_64.zip",
    [switch]$RecordShaders,
    [switch]$Debug
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
Set-Location $RepoRoot

Write-Host "=== Zero Depth 4.8 Windows x86-64 Export ==="
Write-Host "Repository root: $RepoRoot"
Write-Host "Preset name:     $PresetName"
Write-Host "Output dir:      $OutputDir"

# 1. Ensure output directory exists
$ResolvedOutputDir = Join-Path $RepoRoot $OutputDir
if (-not (Test-Path $ResolvedOutputDir)) {
    New-Item -ItemType Directory -Path $ResolvedOutputDir -Force | Out-Null
}

$ExePath = Join-Path $ResolvedOutputDir "game.exe"
$PckPath = Join-Path $ResolvedOutputDir "game.pck"
$ArchivePath = Join-Path $ResolvedOutputDir $ArchiveName
$ChecksumsPath = Join-Path $ResolvedOutputDir "SHA256SUMS.txt"

# 2. Verify export presets file exists
$PresetsFile = Join-Path $RepoRoot "export_presets.cfg"
if (-not (Test-Path $PresetsFile)) {
    Write-Error "Missing export_presets.cfg in repository root."
    exit 1
}

# 3. Locate Godot binary (CI sets GODOT_CONSOLE to the console wrapper, called by its own name)
$GodotBin = $env:GODOT_CONSOLE

# Give an explicitly selected portable editor precedence over a global install.

if (-not $GodotBin -and $env:GODOT -and (Test-Path $env:GODOT)) {
    if ($env:GODOT.EndsWith(".exe")) {
        $GodotBin = $env:GODOT
    } elseif (Test-Path "$($env:GODOT).exe") {
        $GodotBin = "$($env:GODOT).exe"
    } else {
        # Extensionless file created by setup-godot on Windows: create .exe copy
        Copy-Item -Path $env:GODOT -Destination "$($env:GODOT).exe" -Force
        $GodotBin = "$($env:GODOT).exe"
    }
}

# Check for Godot executables in standard setup-godot directories
if (-not $GodotBin) {
    $ConsoleExe = Get-ChildItem -Path "$env:USERPROFILE\godot" -Filter "*console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($ConsoleExe) { $GodotBin = $ConsoleExe.FullName }
}
if (-not $GodotBin -or -not (Test-Path $GodotBin)) {
    $GodotExe = Get-ChildItem -Path "$env:USERPROFILE\godot" -Filter "Godot*.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($GodotExe) {
        $GodotBin = $GodotExe.FullName
    }
}

# Check PATH
if (-not $GodotBin) {
    $Cmd = Get-Command "godot" -ErrorAction SilentlyContinue
    if ($Cmd) {
        $GodotBin = $Cmd.Source
    }
}

if (-not $GodotBin) {
    $GodotBin = "godot"
}

Write-Host "Using Godot binary: $GodotBin"
$version = (& $GodotBin --version | Select-Object -Last 1)
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.8\.stable\.') {
    throw "Expected Godot 4.8 stable, got $version"
}

# 4. Clean build artifacts after validating the engine pin.
if (Test-Path $ExePath) { Remove-Item $ExePath -Force }
if (Test-Path $PckPath) { Remove-Item $PckPath -Force }
if (Test-Path $ArchivePath) { Remove-Item $ArchivePath -Force }
Get-ChildItem -Path $ResolvedOutputDir -Filter "*.dll" -ErrorAction SilentlyContinue | Remove-Item -Force
if (Test-Path $ChecksumsPath) { Remove-Item $ChecksumsPath -Force }

if ($RecordShaders) {
    & (Join-Path $ScriptDir 'prepare_windows_shaders.ps1') -GodotBin $GodotBin -PresetName $PresetName
}

# Preserve both logs in build/windows. The ZIP is assembled from an explicit
# allowlist and contains none of the logs. Godot can report errors with exit 0.
function Confirm-GodotStage([string]$Label, [int]$ExitCode, [string]$StdOut, [string]$StdErr) {
    Write-Host "$Label exited with code $ExitCode"
    foreach ($log in $StdOut, $StdErr) {
        Write-Host "=== $log ==="
        Get-Content -LiteralPath $log | Write-Host
    }
    if ($ExitCode -ne 0 -or (Select-String -LiteralPath $StdOut,$StdErr -Pattern '\bERROR:|Failed to load script' -Quiet)) {
        throw "$Label failed. See $StdOut and $StdErr."
    }
}

# These rows are cheap to regenerate and must always match the current animation code.
$BakeOut = Join-Path $ResolvedOutputDir "godot_bake_stdout.log"
$BakeErr = Join-Path $ResolvedOutputDir "godot_bake_stderr.log"
$BakeArgs = "--headless --path `"$RepoRoot`" -s scripts/assets/bake_pose_tables.gd"
$Bake = Start-Process -FilePath $GodotBin -ArgumentList $BakeArgs -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput $BakeOut -RedirectStandardError $BakeErr
Confirm-GodotStage 'Enemy pose bake' $Bake.ExitCode $BakeOut $BakeErr

# 5. Run Godot export
$ExportMode = if ($Debug) { "--export-debug" } else { "--export-release" }
Write-Host "Executing: $GodotBin --headless --path `"$RepoRoot`" $ExportMode `"$PresetName`" `"$ExePath`""

$StdOutLog = Join-Path $ResolvedOutputDir "godot_export_stdout.log"
$StdErrLog = Join-Path $ResolvedOutputDir "godot_export_stderr.log"

$ArgString = "--headless --path `"$RepoRoot`" $ExportMode `"$PresetName`" `"$ExePath`""
$PreviousPoseFlag = $env:ZERO_DEPTH_BAKED_POSES
try {
    $env:ZERO_DEPTH_BAKED_POSES = '1'
    $p = Start-Process -FilePath $GodotBin -ArgumentList $ArgString -WindowStyle Hidden -Wait -PassThru -RedirectStandardOutput $StdOutLog -RedirectStandardError $StdErrLog
    $GodotExit = $p.ExitCode
} finally {
    $env:ZERO_DEPTH_BAKED_POSES = $PreviousPoseFlag
}

Confirm-GodotStage 'Windows export' $GodotExit $StdOutLog $StdErrLog
if (!(Select-String -LiteralPath $StdOutLog -Pattern 'Bundled [1-9][0-9]* enemy pose tables' -Quiet)) {
    throw "Missing baked poses. Check the transition_shaders plugin and $StdOutLog."
}

# 6. Both Windows presets require a separate pack and the matching native library.
$TargetMode = if ($Debug) { "debug" } else { "release" }
$NativePath = Join-Path $ResolvedOutputDir "zd_native.windows.template_$TargetMode.x86_64.dll"
foreach ($path in @($ExePath, $PckPath, $NativePath)) {
    if (!(Test-Path -LiteralPath $path -PathType Leaf) -or !(Get-Item -LiteralPath $path).Length) {
        throw "Export failed to produce $path"
    }
}

Write-Host "Export binary produced: $ExePath"

# 7. Package into clean distribution archive
Write-Host "Packaging archive: $ArchivePath"
Push-Location $ResolvedOutputDir
try {
    $ArchiveFiles = @("game.exe")
    if (Test-Path "game.pck") {
        Write-Host "Including data pack: game.pck"
        $ArchiveFiles += "game.pck"
    }
    # The native library (native/README.md): Godot's export copies it beside the executable
    $Libraries = @(Get-ChildItem -Path . -Filter "*.dll" | Select-Object -ExpandProperty Name)
    foreach ($Lib in $Libraries) {
        Write-Host "Including native library: $Lib"
        $ArchiveFiles += $Lib
    }
    Compress-Archive -Path $ArchiveFiles -DestinationPath $ArchiveName -Force
} finally {
    Pop-Location
}

# 8. Generate and display SHA-256 hashes
Write-Host "Calculating SHA-256 checksums..."
$ChecksumLines = @()

$ExeHash = (Get-FileHash -Path $ExePath -Algorithm SHA256).Hash.ToLower()
$ChecksumLines += "$ExeHash  game.exe"
Write-Host "  game.exe: $ExeHash"

if (Test-Path $PckPath) {
    $PckHash = (Get-FileHash -Path $PckPath -Algorithm SHA256).Hash.ToLower()
    $ChecksumLines += "$PckHash  game.pck"
    Write-Host "  game.pck: $PckHash"
}

foreach ($Lib in $Libraries) {
    $LibHash = (Get-FileHash -Path (Join-Path $ResolvedOutputDir $Lib) -Algorithm SHA256).Hash.ToLower()
    $ChecksumLines += "$LibHash  $Lib"
    Write-Host "  ${Lib}: $LibHash"
}

$ArchiveHash = (Get-FileHash -Path $ArchivePath -Algorithm SHA256).Hash.ToLower()
$ChecksumLines += "$ArchiveHash  $ArchiveName"
Write-Host ("  {0}: {1}" -f $ArchiveName, $ArchiveHash)

$ChecksumLines | Out-File -FilePath $ChecksumsPath -Encoding utf8 -Force
Write-Host "Checksums written to $ChecksumsPath"
Write-Host "=== Zero Depth 4.8 Windows Export Complete ==="
exit 0
