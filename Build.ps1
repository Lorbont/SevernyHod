param(
    [ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version,
    [string]$Godot = $env:GODOT4
)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
$cache = Join-Path $PSScriptRoot '.check'
$dist = Join-Path $PSScriptRoot 'dist'
foreach ($dir in @($cache,$dist)) {
    [IO.Directory]::CreateDirectory($dir) | Out-Null
    [IO.File]::WriteAllText((Join-Path $dir '.gdignore'), '')
}
$config = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'project.godot'))
$current = [version]([regex]::Match($config,'config/version="(\d+\.\d+\.\d+)"').Groups[1].Value)
$last = Get-ChildItem -LiteralPath $dist -Directory | Where-Object Name -Match '^v\d+\.\d+\.\d+$' |
    ForEach-Object { [version]$_.Name.Substring(1) } | Sort-Object -Descending | Select-Object -First 1
if (!$Version) {
    $Version = $current.ToString()
    if ($last -and $last -ge $current) {
        $Version = '{0}.{1}.{2}' -f $last.Major,$last.Minor,($last.Build + 1)
    }
}
$destination = Join-Path $dist "v$Version"
if (Test-Path -LiteralPath $destination) { throw "Version v$Version already exists. Existing builds are never overwritten." }
if (!$Godot) {
    $Godot = "$env:USERPROFILE\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
    if (!(Test-Path -LiteralPath $Godot)) {
        $Godot = (Get-Command godot4.exe,godot.exe -ErrorAction SilentlyContinue | Select-Object -First 1).Source
    }
}
if (!$Godot -or !(Test-Path -LiteralPath $Godot)) { throw 'Set GODOT4 to the path to Godot 4.8 stable.' }
$Godot = (Resolve-Path -LiteralPath $Godot).Path
$console = $Godot -replace '(?<!_console)\.exe$','_console.exe'
if (Test-Path -LiteralPath $console) { $Godot = $console }
$template = Join-Path $cache 'windows_release_x86_64.exe'
if (!(Test-Path -LiteralPath $template)) {
    $template = Join-Path $env:APPDATA 'Godot\export_templates\4.8.stable\windows_release_x86_64.exe'
}
if (!(Test-Path -LiteralPath $template)) { throw 'Install Godot 4.8 stable export templates in Godot.' }
if ((Get-FileHash -LiteralPath $template -Algorithm SHA256).Hash -ne '582330ED96D4981BC408E6DB5CF2C46033C5E46C43254F229A6AB1EE1711F9EB') {
    throw 'Expected the official Godot 4.8 stable Windows x86_64 release template.'
}

# Export a snapshot so the editor, previous versions and build outputs stay independent.
$work = Join-Path $cache ('build-' + [guid]::NewGuid().ToString('N'))
$source = Join-Path $work 'source'
$release = Join-Path $work 'release'
$win = Join-Path $release 'Windows-x64'
[IO.Directory]::CreateDirectory($source) | Out-Null
[IO.Directory]::CreateDirectory($win) | Out-Null
$files = 'src','tests','tools','AGENTS.md','README.md','Start.cmd','Build.cmd','Build.ps1','project.godot','locomotive.json','main.tscn','icon.svg','export_presets.cfg','.gitignore'
Copy-Item -LiteralPath $files -Destination $source -Recurse
$config = $config -replace 'config/version="[^"]+"',('config/version="' + $Version + '"')
[IO.File]::WriteAllText((Join-Path $source 'project.godot'),$config,$utf8)
$base = "SevernyHod-v$Version"
Compress-Archive -Path "$source\*" -DestinationPath "$release\$base-Source.zip" -CompressionLevel Optimal
$presetFile = Join-Path $source 'export_presets.cfg'
$preset = [IO.File]::ReadAllText($presetFile).Replace('custom_template/release=""', ('custom_template/release="' + $template.Replace('\','/') + '"'))
[IO.File]::WriteAllText($presetFile,$preset,$utf8)

function Invoke-GodotBuildStep([string]$Name,[string]$Program,[string[]]$Arguments) {
    $outLog = Join-Path $work "$Name.out"
    $errLog = Join-Path $work "$Name.err"
    $proc = Start-Process -FilePath $Program -ArgumentList $Arguments -WorkingDirectory $source -PassThru -Wait -WindowStyle Hidden -RedirectStandardOutput $outLog -RedirectStandardError $errLog
    if ($proc.ExitCode -ne 0 -or (Select-String -Path $errLog,$outLog -Pattern 'SCRIPT ERROR:|ERROR:' -Quiet)) {
        Get-Content -LiteralPath $outLog,$errLog -Tail 30
        throw "Failed at $Name. Check $work"
    }
}
Write-Host "Building $base for Windows x64"
$exe = Join-Path $win 'SevernyHod.exe'
Invoke-GodotBuildStep 'import' $Godot @('--headless','--path','.','--import')
Invoke-GodotBuildStep 'rig' $Godot @('--headless','--path','.','--script','res://tests/rig.gd')
Invoke-GodotBuildStep 'physics' $Godot @('--headless','--path','.','--script','res://tests/physics.gd','--quit-after','12')
Invoke-GodotBuildStep 'crew' $Godot @('--headless','--path','.','--script','res://tests/crew.gd','--quit-after','12')
Invoke-GodotBuildStep 'journey' $Godot @('--headless','--path','.','--script','res://tests/journey.gd','--quit-after','12')
Invoke-GodotBuildStep 'watch' $Godot @('--headless','--path','.','--script','res://tests/watch.gd','--quit-after','12')
Invoke-GodotBuildStep 'route_signs' $Godot @('--headless','--path','.','--script','res://tests/route_signs.gd','--quit-after','12')
Invoke-GodotBuildStep 'dispatch' $Godot @('--headless','--path','.','--script','res://tests/dispatch.gd','--quit-after','12')
Invoke-GodotBuildStep 'license' $Godot @('--headless','--path','.','--script','res://tools/licenses.gd','--',('"' + $win + '\Godot-Licenses.txt"'))
Invoke-GodotBuildStep 'export' $Godot @('--headless','--path','.','--export-release','"Windows x64"',('"' + $exe + '"'))
if (!(Test-Path -LiteralPath $exe)) { throw 'Godot did not generate the executable.' }
Invoke-GodotBuildStep 'smoke' $exe @('--headless','--quit-after','12')
Copy-Item -LiteralPath (Join-Path $source 'src/nature/EZ-Tree-LICENSE.txt'),(Join-Path $source 'src/nature/Sources.txt') -Destination $win
$guide = [IO.File]::ReadAllText((Join-Path $source 'tools\Play.txt')).Replace('{VERSION}',$Version)
[IO.File]::WriteAllText((Join-Path $win 'Play.txt'),$guide,[Text.Encoding]::UTF8)
Compress-Archive -Path "$win\*" -DestinationPath "$release\$base-Windows-x64.zip" -CompressionLevel Optimal

# Publish by a same-volume directory rename, which fails if another build got there first.
$builtPath = (Resolve-Path -LiteralPath $release).Path
if (!$builtPath.StartsWith($cache + '\build-') -or (Split-Path $builtPath -Leaf) -ne 'release' -or
    (Split-Path $destination -Parent) -ne $dist) { throw 'Unexpected publication path.' }
[IO.Directory]::Move($builtPath, $destination)
if ([version]$Version -ge $current) {
    [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'project.godot'),$config,$utf8)
}
Write-Host "Ready: $destination\Windows-x64\SevernyHod.exe"
