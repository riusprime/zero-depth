<#
.SYNOPSIS
  Record Vulkan shader bytecode from actual transitions, including procedural materials.
.DESCRIPTION
  Run locally on the Windows Vulkan renderer with the matching editor and native DLL.
  The temporary profile stays under build/. Only intermediate shader programs go into the export add-on.
#>
param(
    [Parameter(Mandatory)][string]$GodotBin,
    [string]$PresetName = "Windows Desktop",
    [switch]$StageOnly,
    # Use only for a reviewed removal of previously shipped release variants.
    [switch]$FreshInventory
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$editor = (Get-Command $GodotBin -CommandType Application | Select-Object -First 1).Source
$version = (& $editor --version | Select-Object -Last 1)
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.8\.stable\.') { throw "Expected Godot 4.8 stable, got $version" }
$runtime = $editor -replace '_console\.exe$', '.exe'
$dll = Join-Path $root 'native/bin/zd_native.windows.template_debug.x86_64.dll'
if (-not (Test-Path -LiteralPath $dll)) { throw "Missing $dll" }
$jobs = (New-Item -ItemType Directory -Force -Path (Join-Path $root 'build/shader-recording')).FullName
if (!(Test-Path -LiteralPath "$jobs/.gdignore")) { New-Item -ItemType File -Path "$jobs/.gdignore" | Out-Null }
$job = (New-Item -ItemType Directory -Path (Join-Path $jobs ([guid]::NewGuid().ToString('N')))).FullName
Write-Host "Shader recording logs and private profile in $job"
$stage = Join-Path $job 'scenes.pck'
$probe = Join-Path $job 'probe.exe'
$runner = Join-Path $job 'transition_frames.gd'
Copy-Item -LiteralPath (Join-Path $root 'scripts/checks/transition_frames.gd') -Destination $runner -Force
Copy-Item -LiteralPath (Join-Path $root 'scripts/checks/transition_route.gd') -Destination $job -Force
Copy-Item -LiteralPath $runtime -Destination $probe -Force
Copy-Item -LiteralPath $dll -Destination $job -Force
$oldAppData = $env:APPDATA
$oldLocalAppData = $env:LOCALAPPDATA
$oldRecord = $env:ZERO_DEPTH_RECORD_SHADERS

function Invoke-ShaderRecordingStep([string]$Label, [string[]]$Arguments) {
    $out = Join-Path $job "$Label.log"
    $err = Join-Path $job "$Label.err"
    $commandLine = ($Arguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $exe = if ($Label -eq 'export') { $editor } else { $probe }
    $proc = Start-Process -FilePath $exe -ArgumentList $commandLine -WorkingDirectory $job -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    # Cold shader compilation on new drivers and Studio can span several minutes.
    if (-not $proc.WaitForExit(1200000)) {
        Stop-Process -InputObject $proc
        throw "Timed out during $Label (see $out)"
    }
    $proc.WaitForExit()
    if ($proc.ExitCode -ne 0) { throw "Failed at $Label (see $err)" }
    if (Select-String -LiteralPath $out,$err -Pattern '\bERROR:|Failed to load script' -Quiet) {
        throw "Godot error during $Label (see $err)"
    }
    return $out
}

# Record the Void, both open gates, the fusion altar and the card coatings.
# These paths are opt-in during a run. The ordinary transition route takes
# the first gate and has no guarantee that it will see any of them.
function Invoke-LongRunRecording([switch]$Boost) {
    $recordScript = Join-Path $job 'long_run_shaders.gd'
    foreach ($place in 'gates', 'void') {
        $label = if ($Boost) { "boost-$place" } else { $place }
        Write-Host "Recording $label"
        $routeArgs = $draw + @('--fixed-fps', '60', '-s', $recordScript, '--', $place, $job, 'record')
        if ($Boost) { $routeArgs += '--boost-graphics' }
        $log = Invoke-ShaderRecordingStep $label $routeArgs
        $motion = if ($Boost) { 'true' } else { 'false' }
        if (!(Select-String -LiteralPath $log -Pattern "^LONG RUN $place motion=$motion samples=[1-9]\d*$" -Quiet)) {
            throw "Incomplete $label recording (see $log)"
        }
    }
}

function Invoke-TransitionRecording([switch]$Boost) {
    $map = @(
        @('gun', 12151695, 6),
        @('summoner', 19, 6),
        @('engineer', 20261006, 5),
        @('blade', 525, 1)
    )
    $visited = @{}
    foreach ($row in $map) {
        $hero, $seed, $n = $row
        $label = if ($Boost) { "boost-$hero" } else { $hero }
        Write-Host "Recording $label, seed $seed, $n transitions"
        $routeArgs = $draw + @(
            '--max-fps', '120', '-s', $runner, '--', "--seed=$seed", "--hero=$hero", "--floors=$n", "--trace=$job/$label.json"
        )
        if ($Boost) { $routeArgs += '--boost-graphics' }
        $record = Invoke-ShaderRecordingStep $label $routeArgs
        $lines = Get-Content -LiteralPath $record
        if ($Boost -and ($lines -notcontains 'BOOST motion primed' -or $lines -notcontains 'BOOST TAA true')) {
            throw "TAA initialization failed during $label"
        }
        if ($lines -notcontains 'TRACE DONE' -or -not ($lines -match "^FLOOR $n ")) {
            throw "$label did not reach the requested floor (see $record)"
        }
        foreach ($line in $lines) {
            if ($line -match '^FLOOR \d+ (\w+)') { $visited[$Matches[1]] = $true }
        }
    }
    if ($visited.Count -lt 9) { throw 'Expected all eight biomes and the final arena' }
}

try {
    # Never train on the player's cache. Use a new directory so all shaders
    # actually run, even when the last export was already precompiled.
    $env:APPDATA = (New-Item -ItemType Directory -Path (Join-Path $job 'Roaming')).FullName
    $env:LOCALAPPDATA = (New-Item -ItemType Directory -Path (Join-Path $job 'Local')).FullName
    $env:ZERO_DEPTH_RECORD_SHADERS = '1'
    $null = Invoke-ShaderRecordingStep 'export' @('--headless', '--path', $root, '--export-pack', $PresetName, $stage)
    if (!(Test-Path -LiteralPath $stage)) { throw "Missing shader recording pack (see $job/export.err)" }
    # The unmodified editor runs these draws, even for the separate-thread Boost preset.
    $draw = @(
        '--main-pack', $stage, '--position', '-4300,-2150', '--windowed', '--disable-vsync',
        '--audio-driver', 'Dummy', '--render-thread', 'safe', '--rendering-driver', 'vulkan',
        '--rendering-method', 'forward_plus', '--quit-after', '36000'
    )
    Invoke-TransitionRecording
    foreach ($script in 'fold_review.gd', 'fold_detail.gd', 'heart_shaders.gd', 'long_run_shaders.gd', 'review_sequence.gd', 'hall_return_review.gd', 'ending_review.gd') {
        Copy-Item -LiteralPath (Join-Path $root "scripts/shots/$script") -Destination $job
    }
    Invoke-LongRunRecording
    $proof = Join-Path $job 'proof'
    $hall = Join-Path $job 'hall_return_review.gd'
    $ending = Join-Path $job 'ending_review.gd'
    $hallLog = Invoke-ShaderRecordingStep 'hall-runes' ($draw + @('--fixed-fps', '60', '-s', $hall, '--', "out=$proof"))
    if (!(Select-String -LiteralPath $hallLog -Pattern '^hall return ' -Quiet)) {
        throw "Incomplete hall rune recording (see $hallLog)"
    }
    $endArgs = $draw + @('--fixed-fps', '60', '-s', $ending, '--', 'starfall', $proof, 'return')
    $endLog = Invoke-ShaderRecordingStep 'loop' $endArgs
    if (!(Select-String -LiteralPath $endLog -Pattern '^FOLD_FRAME .*starfall-after\.png ' -Quiet)) {
        throw "Incomplete Loop reveal recording (see $endLog)"
    }
    # The portal route never casts spells in the Trial arena. Exercise the
    # shared combat materials and the court in the same disposable profile.
    $casts = Join-Path $job 'trial_casts.gd'
    Copy-Item -LiteralPath (Join-Path $root 'scripts/shots/trial_casts.gd') -Destination $casts -Force
    $spells = @('ice_lances', 'blood_thorns', 'sky_strike', 'static_field', 'burning_ground', 'fireball')
    Write-Host "Recording the Trial arena and $($spells.Count) spells"
    $trialArgs = $draw + @('--fixed-fps', '60', '-s', $casts, '--') + $spells
    $trialLog = Invoke-ShaderRecordingStep 'trials' $trialArgs
    $trialLines = Get-Content -LiteralPath $trialLog
    if ($trialLines -notcontains "STUDIES $($spells.Count)") { throw 'Incomplete Trial shader pass' }
    foreach ($spell in $spells) {
        if (-not ($trialLines -match "^SPELL $spell at [0-9]+$")) { throw "Missing Trial cast for $spell" }
    }
    # Resolve the game's actual custom user directory inside this run's fresh APPDATA.
    $markers = @(Get-ChildItem -LiteralPath $env:APPDATA -Filter 'boot_warm.cfg' -File -Recurse)
    if ($markers.Count -ne 1) { throw "Expected one boot marker under $env:APPDATA" }
    $profile = $markers[0].Directory.FullName
    $marker = Get-Content -LiteralPath $markers[0].FullName -Raw
    if ($marker -notmatch 'build="[^|]*\|([a-f0-9]{40})\|') { throw 'Unknown Godot build' }
    $engine = $Matches[1]
    if (!$version.EndsWith($engine.Substring(0,9))) { throw "Unexpected runtime $engine for $version" }
    $cache = Join-Path $profile 'shader_cache'
    $packer = Join-Path $PSScriptRoot 'pack_windows_shaders.ps1'
    # Keep both archives below the Git hosting file limit. Any overflow goes in
    # the supplemental recording along with the additional Studio materials.
    & $packer -Source $cache -EngineHash $engine -OutputDirectory $job -BaseLimitMiB 88

    Write-Host 'Recording Studio robes, elites, boss attacks, enemies and heat effects'
    $studio = Join-Path $job 'studio_shaders.gd'
    Copy-Item -LiteralPath (Join-Path $root 'scripts/shots/studio_shaders.gd') -Destination $studio
    $studioLog = Invoke-ShaderRecordingStep 'studio' ($draw + @('--fixed-fps', '60', '-s', $studio))
    if (!(Select-String -LiteralPath $studioLog -Pattern '^STUDIO DONE [1-9]\d*$' -Quiet)) {
        throw "Incomplete Studio shader pass (see $studioLog)"
    }
    Write-Host 'Recording the high-density hero, enemy, boss and active effect gallery pages'
    $galleryArgs = $draw + @('--fixed-fps', '30', '--resolution', '960x540', '-s', $studio, '--', '--effects')
    $galleryLog = Invoke-ShaderRecordingStep 'effects' $galleryArgs
    if (!(Select-String -LiteralPath $galleryLog -Pattern '^EFFECTS DONE [1-9]\d*$' -Quiet)) {
        throw "Incomplete effects pass (see $galleryLog)"
    }
    # The timing route uses the generic in-memory profile. Cover the motion
    # vector shaders used by the shipped Boost graphics as well.
    Invoke-TransitionRecording -Boost
    Invoke-LongRunRecording -Boost
    if (!$FreshInventory) {
        & (Join-Path $PSScriptRoot 'retain_windows_shaders.ps1') -Cache $cache -EngineHash $engine
    }
    & $packer -Source $cache -EngineHash $engine -OutputDirectory $job -Art
    # If motion-vector variants make the supplemental ZIP too large, split
    # the complete set again at a deterministic boundary. Both are bundled.
    $primary = Join-Path $job "vulkan-$engine.zip"
    $supplement = Join-Path $job "vulkan-$engine-art.zip"
    if ((Get-Item -LiteralPath $supplement).Length -ge 98MB) {
        & $packer -Source $cache -EngineHash $engine -OutputDirectory $job -BaseLimitMiB 94
        & $packer -Source $cache -EngineHash $engine -OutputDirectory $job -Art
    }
    foreach ($path in $primary, $supplement) {
        if ((Get-Item -LiteralPath $path).Length -ge 100MB) {
            throw "Shader archive is too large for the repository. Review $path"
        }
    }
    if ($StageOnly) {
        Write-Host "Staged recordings for review in $job"
        return
    }
    foreach ($archive in "vulkan-$engine.zip", "vulkan-$engine-art.zip") {
        Copy-Item -LiteralPath (Join-Path $job $archive) -Destination (Join-Path $root 'addons/transition_shaders') -Force
    }
} finally {
    $env:APPDATA = $oldAppData
    $env:LOCALAPPDATA = $oldLocalAppData
    $env:ZERO_DEPTH_RECORD_SHADERS = $oldRecord
}
