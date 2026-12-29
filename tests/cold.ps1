# The two sealed parents contain the same edited samples after the recovery tests.
param([ValidatePattern('^[a-z][a-z0-9-]+$')][string]$Run='cold')
$ErrorActionPreference='Stop'
$lab="$PSScriptRoot\..\scripts\lab.ps1"
$out="$PSScriptRoot\..\dist"
foreach ($i in 0..2) {
    foreach ($parent in 'acceptance','prepared') {
        $name="$Run-$parent-$i"
        & $lab boot $name $parent
        Start-Sleep 25
        $guest=@'
if (Test-Path bench.txt) {throw 'Test output already exists'}
Set-Content cold.txt INDEX
./desktop.ps1 bench.ps1
$end=(Get-Date).AddSeconds(130)
do {
    Start-Sleep 3
    $info=Get-ScheduledTaskInfo WPS-Lab-Desktop
    if ((Get-Date) -ge $end) {throw 'Benchmark timeout'}
} while ((Get-ScheduledTask WPS-Lab-Desktop).State -eq 'Running')
if ($info.LastTaskResult -or @(Get-Content bench.txt).Count -ne 3) {throw 'Incomplete benchmark'}
Get-Content bench.txt | ConvertFrom-Json | Format-Table editor,windowMs,copyMs
'@
        & $lab run -Command ($guest.Replace('INDEX',"$i"))
        & $lab get -File bench.txt
        Copy-Item "$out\bench.txt" "$out\$name.txt"
        & $lab stop
    }
}
