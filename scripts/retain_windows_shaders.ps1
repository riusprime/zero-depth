<#
.SYNOPSIS
  Carry reviewed, matching Boost programs into a private recording before the art pass.
.DESCRIPTION
  The stock editor misses some release-only material variants. Use only a complete
  pair for this exact engine. Never read a driver cache or edit a live profile.
#>
param(
    [Parameter(Mandatory)][string]$Cache,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{40}$')][string]$EngineHash,
    [string]$ArchiveDirectory = (Join-Path (Split-Path -Parent $PSScriptRoot) 'addons/transition_shaders')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$folder = (Resolve-Path -LiteralPath $Cache).Path
if ($folder.Replace('\', '/') -notmatch '/build/shader-recording/[a-f0-9]{32}/Roaming/[^/]+/shader_cache$') {
    throw 'Only use the private shader recording profile'
}
$marker = Get-Content -LiteralPath (Join-Path (Split-Path -Parent $folder) 'boot_warm.cfg') -Raw
if ($marker -cnotmatch ('build="[^|]*\|' + $EngineHash + '\|')) { throw 'Unexpected recording engine' }
$primary = Join-Path $ArchiveDirectory "vulkan-$EngineHash.zip"
$art = Join-Path $ArchiveDirectory "vulkan-$EngineHash-art.zip"
$pair = @($primary, $art | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf })
if (!$pair.Count) { Write-Host "No previous recording for $EngineHash"; return }
if ($pair.Count -ne 2) { throw 'Expected both previous shader archives' }

$groups = @{}
$retained = 0
foreach ($path in $pair) {
    $source = [IO.Compression.ZipFile]::OpenRead($path)
    try {
        if (!$source.Entries.Count) { throw "Empty shader archive $path" }
        foreach ($entry in $source.Entries) {
            $name = $entry.FullName
            if ($name -cnotmatch '^[A-Za-z0-9_]+ShaderRD/[0-9a-f]{64}/[0-9a-f]{40}\.vulkan\.cache\z') {
                throw "Unexpected archive member $name"
            }
            if ($groups.ContainsKey($name)) { throw "Duplicate shader group $name" }
            $groups.Add($name, $true)
            $dest = Join-Path $folder $name
            $stream = $entry.Open()
            try {
                if (Test-Path -LiteralPath $dest -PathType Leaf) {
                    $old = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash
                    $new = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
                    if ($new -ne $old) { throw "Conflicting variants in $name. Check both recordings before replacing them." }
                    continue
                }
                $inputBytes = [IO.BinaryReader]::new($stream)
                $bytes = $inputBytes.ReadBytes([int]$entry.Length)
                if ($bytes.Length -ne $entry.Length -or $bytes.Length -lt 16 -or
                    [Text.Encoding]::ASCII.GetString($bytes, 0, 4) -cne 'GDSC' -or
                    [BitConverter]::ToUInt32($bytes, 4) -ne 4) { throw "Invalid shader data $name" }
                $count = [BitConverter]::ToUInt32($bytes, 8)
                $offset = 12L
                if (!$count -or $count -gt 65535) { throw "Invalid shader count $name" }
                for ($i = 0; $i -lt $count; $i++) {
                    $offset += 4L + [BitConverter]::ToUInt32($bytes, $offset)
                }
                if ($offset -ne $bytes.Length -or $offset -eq (12 + 4 * $count)) { throw "Invalid shader size $name" }
                [void][IO.Directory]::CreateDirectory((Split-Path -Parent $dest))
                $file = [IO.File]::Open($dest, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
                try { $file.Write($bytes, 0, $bytes.Length) } finally { $file.Dispose() }
                $retained++
            } finally { $stream.Dispose() }
        }
    } finally { $source.Dispose() }
}
Write-Host "Retained $retained additional Vulkan shader groups from $($groups.Count) reviewed groups"
