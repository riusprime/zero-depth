# Check the Windows shader recording helper with two small synthetic groups.
# All fixtures stay under build/. This check does not launch Godot.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$game=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$script=Join-Path $game 'scripts/retain_windows_shaders.ps1'
$engine='6b1d9928daae3867beddb1110a99468b4b09cf34'
foreach ($file in @($script,(Join-Path $game 'scripts/prepare_windows_shaders.ps1'))) {
    $failures=$null
    [void][Management.Automation.Language.Parser]::ParseFile($file,[ref]$null,[ref]$failures)
    if($failures.Count){throw $failures[0]}
}
$base=Join-Path $game ('build/program-tests/'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($base)
[IO.File]::WriteAllText((Join-Path $base '.gdignore'),'')
$ok=[byte[]](71,68,83,67,4,0,0,0,1,0,0,0,1,0,0,0,17)
$name='TestShaderRD/'+('1'*64)+'/'+('2'*40)+'.vulkan.cache'
$other=$name.Replace('22','33')
function New-ExampleArchive([string]$location,[string]$key,[byte[]]$data) {
    $zip=[IO.Compression.ZipFile]::Open($location,[IO.Compression.ZipArchiveMode]::Create)
    try{
        $entry=$zip.CreateEntry($key)
        $stream=$entry.Open()
        try{$stream.Write($data,0,$data.Length)}finally{$stream.Dispose()}
    }finally{$zip.Dispose()}
}
foreach($test in @('retain','empty','single','badname','broken','oldformat','duplicate','conflict','live','engine','invalidslot')){
    $dir=Join-Path $base $test
    $profile=Join-Path $dir ('build/shader-recording/'+('a'*32)+'/Roaming/Example')
    if($test -eq 'live'){$profile=Join-Path $dir 'Roaming/Example'}
    $cache=Join-Path $profile 'shader_cache'
    [void][IO.Directory]::CreateDirectory($cache)
    $revision=if($test -eq 'engine'){'e'*40}else{$engine}
    [IO.File]::WriteAllText((Join-Path $profile 'boot_warm.cfg'),('build="ex|'+$revision+'|unit"'))
    $key=if($test -eq 'badname'){'../outside'}elseif($test -eq 'duplicate'){$name}else{$other}
    $sample=$ok.Clone()
    if($test -eq 'oldformat'){$sample[4]=3}
    if($test -eq 'broken'){$sample[0]=42}
    if($test -eq 'invalidslot'){$sample[12]=29}
    if($test -ne 'empty'){New-ExampleArchive "$dir/vulkan-$engine.zip" $name $ok}
    if($test -notin @('empty','single')){New-ExampleArchive "$dir/vulkan-$engine-art.zip" $key $sample}
    if($test -in @('retain','conflict')){
        if($test -eq 'conflict'){$sample[16]=19}
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent (Join-Path $cache $name)))
        [IO.File]::WriteAllBytes((Join-Path $cache $name),$sample)
    }
    $errorText=$null
    try {& $script -ArchiveDirectory $dir -EngineHash $engine -Cache $cache} catch {$errorText=$_.Exception.Message}
    if($test -eq 'retain'){
        if ($errorText){throw $errorText}
        foreach($file in @($name,$other)){
            if([BitConverter]::ToString([IO.File]::ReadAllBytes((Join-Path $cache $file))) -ne [BitConverter]::ToString($ok)){throw 'Invalid retained group'}
        }
        & $script -ArchiveDirectory $dir -EngineHash $engine -Cache $cache
    }elseif($test -eq 'empty'){
        if($errorText){throw $errorText}
    }else{
        $reason=@{
            single='Expected both'
            badname='Unexpected archive member'
            broken='Invalid shader data'
            oldformat='Invalid shader data'
            duplicate='Duplicate shader group'
            conflict='Conflicting variants'
            live='Only use the private'
            engine='Unexpected recording engine'
            invalidslot='Invalid shader size'
        }
        if(!$errorText -or !$errorText.StartsWith($reason[$test])){throw "Unexpected result for $test ($errorText)"}
        if($test -eq 'conflict' -and [IO.File]::ReadAllBytes((Join-Path $cache $name))[16] -ne 19){
            throw 'Retaining old entries overwrote a conflicting new recording'
        }
    }
    if(Test-Path -LiteralPath "$profile/outside"){throw 'Unexpected file'}
}
Write-Host 'All eleven shader retention cases passed.'
