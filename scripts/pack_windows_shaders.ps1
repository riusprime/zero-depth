# Package only the renderer's intermediate Vulkan programs. Driver pipeline
# caches and all other files from the temporary user directory stay local.
param(
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{40}$')][string]$EngineHash,
    [switch]$Art,
    [string]$OutputDirectory,
    # Limit the base ZIP when a second -Art run will package the remainder.
    [ValidateRange(0, 98)][int]$BaseLimitMiB = 0
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
if ($Art -and $BaseLimitMiB) { throw 'Set the size limit on the first pass only' }
$from = (Resolve-Path -LiteralPath $Source).Path.TrimEnd('\','/')
$root = Join-Path (Split-Path -Parent $PSScriptRoot) 'addons/transition_shaders'
if ($OutputDirectory) { $root = (Resolve-Path -LiteralPath $OutputDirectory).Path }
$target = Join-Path $root "vulkan-$EngineHash.zip"
$shared = @{}
if ($Art) {
    $base = [System.IO.Compression.ZipFile]::OpenRead($target)
    try {
        foreach ($entry in $base.Entries) { $shared[$entry.FullName] = $true }
    } finally { $base.Dispose() }
    $target = Join-Path $root "vulkan-$EngineHash-art.zip"
}
$temporary = "$target.$([guid]::NewGuid().ToString('N')).tmp"
$output = [IO.File]::Open($temporary, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
$archive = [IO.Compression.ZipArchive]::new($output, [IO.Compression.ZipArchiveMode]::Create)
$total = 0
try {
    foreach ($file in Get-ChildItem -LiteralPath $from -Filter '*.vulkan.cache' -File -Recurse | Sort-Object FullName) {
        $path = $file.FullName.Substring($from.Length + 1).Replace('\', '/')
        if ($path -cnotmatch '^[A-Za-z0-9_]+ShaderRD/[0-9a-f]{64}/[0-9a-f]{40}\.vulkan\.cache$') { continue }
        if ($shared.ContainsKey($path)) { continue }
        $bytes = [IO.File]::ReadAllBytes($file.FullName)
        if ([Text.Encoding]::ASCII.GetString($bytes, 0, 4) -cne 'GDSC') { throw "Invalid shader $path" }
        $item = $archive.CreateEntry($path, [IO.Compression.CompressionLevel]::Optimal)
        $item.LastWriteTime = [DateTimeOffset]::new(2000, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
        $stream = $item.Open()
        try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
        $total++
        if ($BaseLimitMiB -and $output.Position -ge ($BaseLimitMiB * 1MB)) { break }
    }
} finally {
    $archive.Dispose()
}
if ($total -eq 0) { throw 'No Vulkan shader groups were recorded' }
Move-Item -LiteralPath $temporary -Destination $target -Force
Write-Host "Prepared $total Vulkan shader groups in $target"
