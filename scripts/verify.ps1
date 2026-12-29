# Ported from riusprime/deathventory@1d697803:scripts/verify.ps1.
# Changes: the native library built first, import; --fixed-fps 60; JUnit output; summary guards (passing count, error strings).
param(
    [string]$TestDirectory = "res://tests"
)

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $ScriptDir
Set-Location $RepoRoot
New-Item -ItemType Directory -Force -Path build | Out-Null
# On CI the console wrapper is called by full path (it can't be renamed); locally `godot` on PATH works.
$Godot = if ($env:GODOT_CONSOLE) { $env:GODOT_CONSOLE } elseif ($env:GODOT) { $env:GODOT } else { "godot" }

# Prefer Git Bash on Windows. The system32 bash.exe launches WSL, which does
# not see Windows paths in GODOT_CONSOLE. CI supplies prebuilt libraries.
$Bash = "bash"
$git = Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($git) {
    $candidate = Join-Path (Split-Path -Parent (Split-Path -Parent $git.Source)) "bin/bash.exe"
    if (Test-Path -LiteralPath $candidate) { $Bash = $candidate }
}
if ($env:ZD_NATIVE_PREBUILT -ne "1") {
    & $Bash scripts/native/build.sh debug *> build/native_build.log
    if ($LASTEXITCODE -ne 0) {
        Get-Content build/native_build.log -Tail 20
        Write-Error "verify: the native library did not build (build/native_build.log)"
    }
}
# Match Windows CI and report failures from either pass, including native crashes.
$previousGodot = $env:GODOT
try {
    $env:GODOT = $Godot.Replace('\', '/')
    & $Bash scripts/native/import.sh build/import.log
    if ($LASTEXITCODE -ne 0) { throw "verify: native import failed (exit $LASTEXITCODE)" }
} finally {
    $env:GODOT = $previousGodot
}

& $Godot --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd "-gdir=$TestDirectory" -ginclude_subdirs `
    "-gjunit_xml_file=build/gut.xml" -gexit *> build/gut.log
$gutExit = $LASTEXITCODE
Get-Content build/gut.log
if ($gutExit -ne 0) { exit $gutExit }

$log = (Get-Content build/gut.log -Raw) -replace '\x1B\[[0-9;]*[mK]', ''
if ($log -notmatch 'Passing Tests\s+(\d+)') { Write-Error "verify: no GUT summary" }
$passing = [int]$Matches[1]
foreach ($p in @('SCRIPT ERROR', 'Parse Error', 'Failed to load script', '\[GUT ERROR\]')) {
    if ($log -match $p) { Write-Error "verify: log contains '$p'" }
}
if ($TestDirectory -eq "res://tests") {
    $min = [int](Get-Content tests/MIN_TEST_COUNT -Raw).Trim()
    if ($passing -lt $min) { Write-Error "verify: $passing passing tests, below the minimum of $min" }
}
Write-Output "verify: ok ($passing passing)"
exit 0
