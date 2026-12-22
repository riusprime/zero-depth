<#
.SYNOPSIS
  Record Vulkan shader bytecode from actual transitions, including procedural materials.
.DESCRIPTION
  Run locally on the Windows Vulkan renderer with the matching editor and native DLL.
  The temporary profile stays under build/. Only intermediate shader programs go into the export add-on.
#>
param(
    [Parameter(Mandatory)][string]$GodotBin,
    [string]$PresetName = "Windows Desktop"
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$editor = (Get-Command $GodotBin -CommandType Application | Select-Object -First 1).Source
$runtime = $editor -replace '_console\.exe$', '.exe'
$dll = Join-Path $root 'native/bin/zd_native.windows.template_debug.x86_64.dll'
if (-not (Test-Path -LiteralPath $dll)) { throw "Missing $dll" }
$job = (New-Item -ItemType Directory -Force -Path (Join-Path $root 'build/shader-recording')).FullName
$stage = Join-Path $job 'scenes.pck'
$probe = Join-Path $job 'probe.exe'
$runner = Join-Path $job 'transition_frames.gd'
Copy-Item -LiteralPath (Join-Path $root 'scripts/checks/transition_frames.gd') -Destination $runner -Force
Copy-Item -LiteralPath (Join-Path $root 'scripts/checks/transition_route.gd') -Destination $job -Force
Copy-Item -LiteralPath $runtime -Destination $probe -Force
Copy-Item -LiteralPath $dll -Destination $job -Force
$oldAppData = $env:APPDATA
$oldRecord = $env:ZERO_DEPTH_RECORD_SHADERS

function Invoke-ShaderRecordingStep([string]$Label, [string[]]$Arguments) {
    $out = Join-Path $job "$Label.log"
    $err = Join-Path $job "$Label.err"
    $commandLine = ($Arguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $proc = Start-Process -FilePath $probe -ArgumentList $commandLine -WorkingDirectory $job -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    if (-not $proc.WaitForExit(480000)) {
        Stop-Process -InputObject $proc
        throw "Timed out during $Label (see $out)"
    }
    if ($proc.ExitCode -ne 0) { throw "Failed at $Label (see $err)" }
    if (Select-String -Path $err -Pattern 'SCRIPT ERROR:|Failed to load script' -Quiet) {
        throw "Script error during $Label (see $err)"
    }
    return $out
}

try {
    # Never train on the player's cache. Use a new directory so all shaders
    # actually run, even when the last export was already precompiled.
    $env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $job ([guid]::NewGuid().ToString('N')))).FullName
    $env:ZERO_DEPTH_RECORD_SHADERS = '1'
    $null = Invoke-ShaderRecordingStep 'export' @('--headless', '--path', $root, '--export-pack', $PresetName, $stage)
    $map = @(
        @('gun', 12151695, 6),
        @('summoner', 19, 6),
        @('engineer', 20261006, 5),
        @('blade', 525, 1)
    )
    $visited = @{}
    foreach ($row in $map) {
        $hero, $seed, $n = $row
        Write-Host "Recording $hero, seed $seed, $n transitions"
        $record = Invoke-ShaderRecordingStep $hero @(
            '--main-pack', $stage, '--position', '-4300,-2150', '--disable-vsync',
            '--audio-driver', 'Dummy', '--max-fps', '120', '--quit-after', '36000',
            '-s', $runner, '--', "--seed=$seed", "--hero=$hero", "--floors=$n", "--trace=$job/$hero.json"
        )
        $lines = Get-Content -LiteralPath $record
        if ($lines -notcontains 'TRACE DONE' -or -not ($lines -match "^FLOOR $n ")) {
            throw "$hero did not reach the requested floor (see $record)"
        }
        foreach ($line in $lines) {
            if ($line -match '^FLOOR \d+ (\w+)') { $visited[$Matches[1]] = $true }
        }
    }
    if ($visited.Count -lt 9) { throw 'Expected all eight biomes and the final arena' }
    # The portal route never casts spells in the Trial arena. Exercise the
    # shared combat materials and the court in the same disposable profile.
    $casts = Join-Path $job 'trial_casts.gd'
    Copy-Item -LiteralPath (Join-Path $root 'scripts/shots/trial_casts.gd') -Destination $casts -Force
    $spells = @('ice_lances', 'blood_thorns', 'sky_strike', 'static_field', 'burning_ground', 'fireball')
    Write-Host "Recording the Trial arena and $($spells.Count) spells"
    $trialArgs = @(
        '--main-pack', $stage, '--position', '-4300,-2150', '--disable-vsync',
        '--audio-driver', 'Dummy', '--fixed-fps', '60', '--quit-after', '36000', '-s', $casts, '--'
    ) + $spells
    $trialLog = Invoke-ShaderRecordingStep 'trials' $trialArgs
    $trialLines = Get-Content -LiteralPath $trialLog
    if ($trialLines -notcontains "STUDIES $($spells.Count)") { throw 'Incomplete Trial shader pass' }
    foreach ($spell in $spells) {
        if (-not ($trialLines -match "^SPELL $spell at [0-9]+$")) { throw "Missing Trial cast for $spell" }
    }
    $profile = Join-Path $env:APPDATA 'Godot/app_userdata/Zero Depth'
    $marker = Get-Content -LiteralPath (Join-Path $profile 'boot_warm.cfg') -Raw
    if ($marker -notmatch 'build="[^|]*\|([a-f0-9]{40})\|') { throw 'Unknown Godot build' }
    $engine = $Matches[1]
    & (Join-Path $PSScriptRoot 'pack_windows_shaders.ps1') -Source (Join-Path $profile 'shader_cache') -EngineHash $engine
} finally {
    $env:APPDATA = $oldAppData
    $env:ZERO_DEPTH_RECORD_SHADERS = $oldRecord
}
