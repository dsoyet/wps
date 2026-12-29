# Guest-only ETW trace for the first online launch or a later offline restart.
param([ValidateSet("online","cycle","offline")][string]$Scenario="cycle")
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Get-Process -Id $PID).SessionId) {throw 'Wrong guest'}
Set-Location $PSScriptRoot
$label="plugins-$Scenario"
'Microsoft-Windows-Kernel-File 0x1000','Microsoft-Windows-Kernel-Process 0x10' | Set-Content providers.txt -Encoding ASCII
logman create trace $label -ets -o "$PSScriptRoot\$label.etl" -pf providers.txt
if ($LASTEXITCODE) {throw 'Trace start failed'}
try {
    & "./$Scenario.ps1"
} finally {
    logman stop $label -ets
}
$names=@{}
$rows=foreach ($e in Get-WinEvent -Path "$label.etl" -Oldest) {
    if ($e.ProviderName -eq 'Microsoft-Windows-Kernel-Process' -and $e.Id -eq 1) {
        [xml]$xml=$e.ToXml()
        $data=@{}
        foreach ($field in $xml.Event.EventData.Data) {$data[$field.Name]=$field.'#text'}
        $names[[int]$data.ProcessID]=Split-Path $data.ImageName -Leaf
    }
    if ($e.ProviderName -ne 'Microsoft-Windows-Kernel-File' -or $e.Id -ne 30) {continue}
    $path=$e.Properties[-1].Value
    if ($path -match '\\Kingsoft\\(wps\\addons\\(list|pool)\\.*|WPS Office\\.*)$') {
        [pscustomobject]@{time=$e.TimeCreated.ToString('HH:mm:ss.fff');process=$names[$e.ProcessId];id=$e.ProcessId;path=$Matches[1]}
    }
}
$rows | Export-Csv "$label.csv" -NoTypeInformation -Encoding UTF8
