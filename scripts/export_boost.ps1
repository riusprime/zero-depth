# Windows Boost release export. Run from a 4.8 checkout with both native DLLs built.
# -AllowRuntimeShaders is for test exports while a new recording is in progress.
param(
    [Parameter(Mandatory)][string]$GodotBin,
    [switch]$ArtPreview,
    [switch]$AllowRuntimeShaders
)
$ErrorActionPreference = 'Stop'

# Recording bypasses the exporter that isolates the preview's save directory.
if ($env:ZERO_DEPTH_RECORD_SHADERS -eq '1') {
    throw 'Unset ZERO_DEPTH_RECORD_SHADERS before exporting a playable build.'
}
$root = Split-Path -Parent $PSScriptRoot
$editor = (Get-Command $GodotBin -CommandType Application | Select-Object -First 1).Source
$version = (& $editor --version | Select-Object -Last 1)
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.8\.stable\.') { throw "Expected Godot 4.8 stable, got $version" }
$dll = 'zd_native.windows.template_release.x86_64.dll'
$template = Join-Path $root 'build/templates/ZeroDepth.exe'
foreach ($f in @($template,"$root/native/bin/$dll","$root/native/bin/zd_native.windows.template_debug.x86_64.dll","$root/native/zd_native.gdextension")) {
    if (!(Test-Path -LiteralPath $f -PathType Leaf)) { throw "Missing $f. See docs/boost/README.md" }
}
$manifest = Get-Content -Raw -LiteralPath "$root/docs/boost/engine/godot-template.json" | ConvertFrom-Json
$expected = $manifest.sha256
$expectedGroups = 0
if (!$AllowRuntimeShaders) {
    $source = $manifest.source
    if ($source -cnotmatch '^[a-f0-9]{40}$' -or !$version.EndsWith(".$($source.Substring(0,9))")) {
        throw "Editor $version does not match the Boost template source $source"
    }
    # The editor and the custom template must agree on this exact pair. The
    # renderer can silently compile missing materials if only one ZIP is present.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    foreach ($name in "vulkan-$source.zip", "vulkan-$source-art.zip") {
        $path = Join-Path $root "addons/transition_shaders/$name"
        if (!(Test-Path -LiteralPath $path -PathType Leaf)) {
            throw "Missing $name. Run scripts/prepare_windows_shaders.ps1 or use -AllowRuntimeShaders for testing."
        }
        $zip = [IO.Compression.ZipFile]::OpenRead($path)
        try {
            if (!$zip.Entries.Count) { throw "Empty shader recording $name" }
            $expectedGroups += $zip.Entries.Count
        } finally { $zip.Dispose() }
    }
}
$actual = (Get-FileHash -LiteralPath $template).Hash
if ($actual -ne $expected) { Write-Warning 'Local template differs from the measured build. Verify the patch set and toolchain.' }
$folder = if ($ArtPreview) { 'build/art-preview' } else { 'build/parallel' }
$out = Join-Path $root $folder
New-Item -ItemType Directory -Force -Path $out | Out-Null
foreach ($dir in @("$root/build/templates",$out)) {
    if (!(Test-Path -LiteralPath "$dir/.gdignore")) { New-Item -ItemType File -Path "$dir/.gdignore" | Out-Null }
}
if ((Test-Path "$root/override.cfg") -or (Test-Path "$out/override.cfg")) { throw 'Remove test overrides from release paths first.' }
$prior = $env:ZERO_DEPTH_BAKED_POSES
$priorPreview = $env:ZERO_DEPTH_ART_PREVIEW
try {
    $env:ZERO_DEPTH_ART_PREVIEW = if ($ArtPreview) { '1' } else { '0' }
    $env:ZERO_DEPTH_BAKED_POSES = '1'
    # Keep local exports PowerShell-only. Mirror scripts/native/import.sh on a
    # fresh checkout. Discovering this extension during the first scan can crash Godot.
    $registration = Join-Path $root '.godot/extension_list.cfg'
    $entry = 'res://native/zd_native.gdextension'
    if (!(Test-Path -LiteralPath $registration)) {
        New-Item -ItemType Directory -Force -Path "$root/.godot" | Out-Null
        New-Item -ItemType File -Path $registration -Value ($entry + [char]10) | Out-Null
    }
    foreach ($pass in 1,2) {
        $log = Join-Path $root "build/boost_import_$pass.log"
        & $editor --headless --path $root --editor --import *> $log
        if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $log -Pattern '\bERROR:|Failed to load script' -Quiet)) {
            Get-Content -LiteralPath $log -Tail 20
            throw "Import $pass failed. See $log"
        }
    }
    if (!(Select-String -LiteralPath $registration -SimpleMatch $entry -Quiet)) {
        throw "The editor did not register $entry"
    }
    & $editor --headless --path $root -s res://scripts/assets/bake_pose_tables.gd
    if ($LASTEXITCODE) { throw 'Pose bake failed' }
    $start = [DateTime]::UtcNow
    $selected = $false
    $poses = 0
    $shaders = 0
    $exportErrors = @()
    & $editor --headless --path $root --export-release 'Windows Boost' "$out/ZeroDepth.exe" 2>&1 | ForEach-Object {
        if ($_ -match 'Bundled (\d+) precompiled Vulkan shader groups') { $shaders = [int]$Matches[1] }
        if ($_ -match 'Bundled (\d+) enemy pose tables') { $poses = [int]$Matches[1] }
        if ($_ -match 'SCRIPT ERROR:|Failed to load script|ERROR: .*(shader recording|precompiled shader|baked pose)') {
            $exportErrors += [string]$_
        }
        if ($_ -match 'Art preview profile selected') { $selected = $true }
        $_
    }
    if ($LASTEXITCODE) { throw 'Boost export failed' }
    if ($exportErrors.Count) { throw "Boost export errors $exportErrors" }
    if (!$poses) { throw 'Missing baked poses. Check the transition_shaders plugin.' }
    if (!$AllowRuntimeShaders -and $shaders -ne $expectedGroups) {
        throw "Expected $expectedGroups distinct precompiled Vulkan shader groups, got $shaders."
    }
    if ($ArtPreview -and !$selected) {
        throw 'Preview profile was not selected. Do not launch this export. Check the transition_shaders plugin.'
    }
    $pack = Get-Item -LiteralPath "$out/ZeroDepth.pck"
    if ($pack.LastWriteTimeUtc -lt $start -or $pack.Length -eq 0) { throw 'No new pack' }
    # Godot embeds the application icon and version in the exported executable.
    if ((Get-FileHash "$out/ZeroDepth.exe").Hash -ne $manifest.exported_exe_sha256) {
        throw 'Unexpected Boost executable. Verify the template, icon and version against the export manifest.'
    }
    if ((Get-FileHash "$out/$dll").Hash -ne (Get-FileHash "$root/native/bin/$dll").Hash) { throw 'Unexpected native library' }
    Copy-Item -LiteralPath "$root/scripts/Play Safe.cmd" -Destination $out -Force
    Get-FileHash -LiteralPath "$out/ZeroDepth.exe","$out/ZeroDepth.pck","$out/$dll"
} finally {
    $env:ZERO_DEPTH_ART_PREVIEW = $priorPreview
    $env:ZERO_DEPTH_BAKED_POSES = $prior
}
