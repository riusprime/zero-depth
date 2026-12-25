# Windows Boost release export. Run from a 4.7.2 checkout with both native DLLs built.
param([Parameter(Mandatory)][string]$GodotBin)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$editor = (Get-Command $GodotBin -CommandType Application | Select-Object -First 1).Source
$version = (& $editor --version | Select-Object -First 1)
if ($version -notmatch '^4\.7\.2\.stable') { throw "Expected Godot 4.7.2 stable, got $version" }
$dll = 'zd_native.windows.template_release.x86_64.dll'
$template = Join-Path $root 'build/templates/ZeroDepth.exe'
foreach ($f in @($template,"$root/native/bin/$dll","$root/native/bin/zd_native.windows.template_debug.x86_64.dll","$root/native/zd_native.gdextension")) {
    if (!(Test-Path -LiteralPath $f -PathType Leaf)) { throw "Missing $f. See docs/boost/README.md" }
}
$expected = (Get-Content -Raw -LiteralPath "$root/docs/boost/engine/godot-template.json" | ConvertFrom-Json).sha256
$actual = (Get-FileHash -LiteralPath $template).Hash
if ($actual -ne $expected) { Write-Warning 'Local template differs from the measured build. Verify the patch set and toolchain.' }
$out = Join-Path $root 'build/parallel'
New-Item -ItemType Directory -Force -Path $out | Out-Null
foreach ($dir in @("$root/build/templates",$out)) {
    if (!(Test-Path -LiteralPath "$dir/.gdignore")) { New-Item -ItemType File -Path "$dir/.gdignore" | Out-Null }
}
if ((Test-Path "$root/override.cfg") -or (Test-Path "$out/override.cfg")) { throw 'Remove test overrides from release paths first.' }
$prior = $env:ZERO_DEPTH_BAKED_POSES
try {
    $env:ZERO_DEPTH_BAKED_POSES = '1'
    foreach ($pass in 1,2) {
        & $editor --headless --path $root --editor --import
        if ($LASTEXITCODE) { throw "Import $pass failed" }
    }
    & $editor --headless --path $root -s res://scripts/assets/bake_pose_tables.gd
    if ($LASTEXITCODE) { throw 'Pose bake failed' }
    $start = [DateTime]::UtcNow
    & $editor --headless --path $root --export-release 'Windows Boost' "$out/ZeroDepth.exe"
    if ($LASTEXITCODE) { throw 'Boost export failed' }
    $pack = Get-Item -LiteralPath "$out/ZeroDepth.pck"
    if ($pack.LastWriteTimeUtc -lt $start -or $pack.Length -eq 0) { throw 'No new pack' }
    if ((Get-FileHash "$out/ZeroDepth.exe").Hash -ne $actual) { throw 'Unexpected template' }
    if ((Get-FileHash "$out/$dll").Hash -ne (Get-FileHash "$root/native/bin/$dll").Hash) { throw 'Unexpected native library' }
    Copy-Item -LiteralPath "$root/scripts/Play Safe.cmd" -Destination $out -Force
    Get-FileHash -LiteralPath "$out/ZeroDepth.exe","$out/ZeroDepth.pck","$out/$dll"
} finally {
    $env:ZERO_DEPTH_BAKED_POSES = $prior
}
