param([Parameter(Mandatory=$true)][string]$Godot,[switch]$Supply,[switch]$Combat)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path $PSScriptRoot)
$Godot = (Resolve-Path -LiteralPath $Godot).Path
New-Item -ItemType Directory -Force .check | Out-Null
$jobs = @()
foreach ($name in 'server','first','second') {
    $mode = if ($name -eq 'server') { '--server' } else { '--join=127.0.0.1' }
    $params = @('--headless','--max-fps','60','--','--verify',$mode)
    if ($Supply) { $params += '--supply' }
    if ($Combat) { $params += '--combat' }
    $jobs += Start-Process -FilePath $Godot -ArgumentList $params -WindowStyle Hidden -PassThru -RedirectStandardOutput ".check/$name.out" -RedirectStandardError ".check/$name.err"
    Start-Sleep -Milliseconds 570
}
$failed = $false
foreach ($job in $jobs) {
    if (!$job.WaitForExit(60000)) { $job.Kill(); $failed=$true }
    if ($job.ExitCode -ne 0) { $failed=$true }
}
foreach ($name in 'server','first','second') {
    Get-Content ".check/$name.out",".check/$name.err" -TotalCount 40
    if (!(Select-String -Quiet -Path ".check/$name.out" -Pattern '0 failures')) { $failed=$true }
    if (Select-String -Quiet -Path ".check/$name.err" -Pattern 'ERROR:|FAIL ') { $failed=$true }
}
if ($failed) { exit 1 }
