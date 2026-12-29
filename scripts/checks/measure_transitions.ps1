<#
.SYNOPSIS
    Record rendered transitions from a Windows data pack, optionally against a previous pack.
.DESCRIPTION
    Default mode uses the matching 64-bit Godot editor and project debug DLL.
    -Standalone runs a private copy of each export with its release library.
    Point -Pack to the PCK next to the executable of the same name.
    -FirstUse gives each standalone build its own fresh executable name.
    No OS or GPU caches are modified by the script.
    -CharacterPlaytest uses the launcher's unlocked roster and private save slot.
    Use -Standalone for cross-version comparisons so each PCK gets its own engine
    and release DLL. -Safe requests safe threading for both sides of the comparison.
    Each pair has separate empty APPDATA and LOCALAPPDATA folders.
    Every second pair runs in reverse order. A repeat reuses its own folder.
    No project saves or input for the player's desktop are used.
    By default, a detected concurrent Godot instance stops the comparison.
    With -AllowBusy each run still logs contention and is for diagnosis only.
#>
param(
    [Parameter(Mandatory)][string]$Pack,
    [string]$BasePack,
    [string]$GodotBin = $env:GODOT_CONSOLE,
    [ValidateSet('gun', 'blade', 'summoner', 'engineer')][string]$Hero = 'gun',
    [int]$Seed = 12151695,
    [ValidateRange(1, 6)][int]$Floors = 6,
    [ValidateRange(1, 10)][int]$Runs = 1,
    [ValidateRange(0, 3)][int]$Calibration = 0,
    [ValidateRange(0, 6)][int]$RepeatFloors = 0,
    [ValidateSet('off', '30', '60', '120', '144')][string]$Cap = 'off',
    [ValidatePattern('^\d+x\d+$')][string]$Resolution = '1920x1080',
    [switch]$Capture,
    [switch]$Standalone,
    [switch]$Safe,
    [switch]$FirstUse,
    [switch]$CharacterPlaytest,
    [switch]$AllowBusy
)
$ErrorActionPreference = 'Stop'
if ($FirstUse -and (-not $Standalone -or $Calibration -gt 0 -or $Runs -ne 1)) {
    throw 'Use -FirstUse with -Standalone, one run and no calibration.'
}
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$route = Join-Path $PSScriptRoot 'transition_route.gd'
$script = Join-Path $PSScriptRoot 'transition_frames.gd'
$job = Join-Path $root ('build/transition-checks/' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$job = (New-Item -ItemType Directory -Path $job).FullName
$null = New-Item -ItemType File -Path (Join-Path $job '.gdignore')
$meta = Join-Path $job 'runs.log'
$probe = Join-Path $job 'zd_transitions.exe'
$packs = [ordered]@{}
if ($BasePack) { $packs['before'] = (Resolve-Path -LiteralPath $BasePack).Path }
$packs['after'] = (Resolve-Path -LiteralPath $Pack).Path
$inputs = @($route)
$copies = @{}
if ($Standalone) {
    # Release templates boot their own scene. Install a profiler only in
    # a new copy. An absolute path works with both custom and default user dirs.
    $routeCopy = Join-Path $job 'transition_route.gd'
    Copy-Item -LiteralPath $route -Destination $routeCopy
    $autoload = 'LoadingRoute="' + $routeCopy.Replace('\', '/') + '"'
    foreach ($key in $packs.Keys) {
        $dst = (New-Item -ItemType Directory -Path (Join-Path $job $key)).FullName
        $exe = [IO.Path]::ChangeExtension($packs[$key], 'exe')
        $dll = Join-Path (Split-Path -Parent $exe) 'zd_native.windows.template_release.x86_64.dll'
        $stem = 'zd_transitions'
        if ($FirstUse) { $stem += "_$key" + '_' + (Split-Path -Leaf $job) }
        $copies[$key] = Join-Path $dst "$stem.exe"
        Copy-Item -LiteralPath $exe -Destination $copies[$key]
        Copy-Item -LiteralPath $packs[$key] -Destination (Join-Path $dst "$stem.pck")
        Copy-Item -LiteralPath $dll -Destination $dst
        Set-Content -LiteralPath (Join-Path $dst 'override.cfg') -Encoding utf8 -Value @('[autoload]', $autoload)
        $inputs += @($copies[$key], (Join-Path $dst (Split-Path $dll -Leaf)))
    }
} else {
    if (-not $GodotBin) { throw 'Set GODOT_CONSOLE or pass -GodotBin.' }
    $editor = (Get-Command $GodotBin -CommandType Application | Select-Object -First 1).Source
    $runtime = $editor -replace '_console\.exe$', '.exe'
    $dll = Join-Path $root 'native/bin/zd_native.windows.template_debug.x86_64.dll'
    Copy-Item -LiteralPath $runtime -Destination $probe
    Copy-Item -LiteralPath $dll -Destination $job
    $inputs += @($probe,$dll,$script)
}

function Write-RunNote([string]$Note) {
    Write-Host $Note
    Add-Content -LiteralPath $meta -Value $Note -Encoding UTF8
}

function Get-RenderProcessCount {
    return @(Get-Process -Name 'godot*','Zero Depth','ZeroDepth','zd_transitions*' -ErrorAction SilentlyContinue).Count
}

function Invoke-RenderedRoute([string]$Build, [string]$Profile, [string]$Name, [int]$Stages) {
    $count = Get-RenderProcessCount
    Write-RunNote "$Name start $(Get-Date -Format o) other_processes=$count"
    if ($count -gt 0 -and -not $AllowBusy) { throw 'Another Godot process would affect the timing.' }
    $env:APPDATA = (New-Item -ItemType Directory -Force -Path (Join-Path $job $Profile)).FullName
    $env:LOCALAPPDATA = (New-Item -ItemType Directory -Force -Path (Join-Path $job "$Profile-local")).FullName
    $log = Join-Path $job "$Name.log"
    $err = Join-Path $job "$Name.err"
    $trace = Join-Path $job "$Name.json"
    $runArgs = @(
        '--position', '-10000,-10000', '--resolution', $Resolution, '--windowed',
        '--audio-driver', 'Dummy', '--max-fps', '144', '--quit-after', '36000'
    )
    if ($Safe) { $runArgs += @('--render-thread', 'safe') }
    $entry = $probe
    $stdout = $log
    if ($Standalone) {
        $entry = $copies[$Build]
        $stdout = Join-Path $job "$Name.stdout"
        $runArgs += @('--log-file', $log)
    } else {
        $runArgs += @('--main-pack', $packs[$Build], '-s', $script)
    }
    $runArgs += @(
        '--', "--seed=$Seed", "--floors=$Stages", "--hero=$Hero", "--trace=$trace", "--cap=$Cap", '--breakdown'
    )
    if ($CharacterPlaytest) { $runArgs += '--character-playtest' }
    if ($Capture) {
        $shots = (New-Item -ItemType Directory -Path (Join-Path $job "$Name-images")).FullName
        $runArgs += "--screenshots=$shots"
    }
    $arguments = ($runArgs | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $proc = Start-Process -FilePath $entry -ArgumentList $arguments -WorkingDirectory (Split-Path -Parent $entry) -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $err
    if (-not $proc.WaitForExit(480000)) {
        Stop-Process -InputObject $proc
        throw "Timeout in $Name. Inspect $log"
    }
    $proc.WaitForExit()
    $lines = Get-Content -LiteralPath $log
    if ($Standalone -and $lines -notcontains 'ROUTE release=true') { throw "Expected a release export. Inspect $log" }
    if ($CharacterPlaytest -and -not ($lines -match 'Character playtest profile active')) {
        throw "The requested playtest profile was unavailable. Inspect $log"
    }
    foreach ($line in $lines) {
        if ($line -match '^(DEVICE |SIZE |RESULT |FLOOR |TRACE DONE)') { Write-RunNote $line }
    }
    Write-RunNote "$Name end $(Get-Date -Format o) other_processes=$(Get-RenderProcessCount) exit=$($proc.ExitCode)"
    if ($proc.ExitCode -ne 0 -or $lines -notcontains 'TRACE DONE' -or
        -not ($lines -match "^FLOOR $Stages ") -or -not (Test-Path -LiteralPath $trace)) {
        throw "$Name failed. Inspect $log and $err"
    }
    if (Select-String -Path $err,$log -Pattern 'SCRIPT ERROR:|Failed to load script' -Quiet) {
        throw "Script error during $Name. Inspect $err"
    }
    if (Select-String -Path $err,$log -Pattern '^ERROR:' -Quiet) {
        Write-RunNote "Engine error logged in $Name. Check shutdown and diagnostics."
    }
}

$previous = $env:APPDATA
$previousLocal = $env:LOCALAPPDATA
try {
    Write-RunNote "Output $job"
    Write-RunNote "seed=$Seed hero=$Hero cap=$Cap resolution=$Resolution capture=$Capture standalone=$Standalone safe=$Safe playtest=$CharacterPlaytest firstUse=$FirstUse"
    if ($AllowBusy) { Write-RunNote 'Diagnostic mode. Other Godot jobs may affect timing.' }
    foreach ($file in $inputs + @($packs.Values)) {
        Write-RunNote "$file $((Get-FileHash -LiteralPath $file).Hash)"
    }
    if ($BasePack) {
        for ($i=1; $i -le $Calibration; $i++) {
            Invoke-RenderedRoute 'before' "cache-calibration$i" "calibration$i" $Floors
        }
    }
    for ($i=1; $i -le $Runs; $i++) {
        $order = @($packs.Keys)
        if (($i % 2) -eq 0) { [array]::Reverse($order) }
        foreach ($build in $order) {
            Invoke-RenderedRoute $build "cache-$build$i" "$build$i" $Floors
        }
    }
    if ($RepeatFloors -gt 0) {
        foreach ($build in $packs.Keys) {
            Invoke-RenderedRoute $build "cache-$build$Runs" "$build-warm" $RepeatFloors
        }
    }
} finally {
    $env:APPDATA = $previous
    $env:LOCALAPPDATA = $previousLocal
}
