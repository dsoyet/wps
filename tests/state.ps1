param([ValidateSet('fresh','settled','recover')][string]$Phase)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong guest'}
Set-Location $PSScriptRoot
function Assert-State($mode,$expected,$changes) {
    $row=./trim.ps1 $mode minimal.json files.csv | ConvertFrom-Json
    $row | ConvertTo-Json -Compress | Tee-Object -FilePath "$PSScriptRoot\$Phase.txt" -Append
    if ($row.state -ne $expected -or $row.changes -ne $changes) {throw "Unexpected $mode result"}
}
switch ($Phase) {
    fresh {
        if (!(Select-String 'Installer exit 0' install.log)) {throw 'Installer did not complete'}
        $plan=./trim.ps1 plan minimal.json files.csv | ConvertFrom-Json
        if ($plan.mode -ne 'dry-run' -or $plan.groups.files.Count -ne 97 -or $plan.tasks.Count -ne 4 -or (Test-Path "$env:LOCALAPPDATA\WPS-Lab-12.2.0.23196")) {throw 'Unexpected plan or side effect'}
        'plan 97 files 4 tasks' | Out-File fresh.txt
        Assert-State apply trimmed 101
        Assert-State apply trimmed 0
    }
    settled {Assert-State verify trimmed 0}
    recover {
        Assert-State verify trimmed 0
        Assert-State restore restored 101
        Assert-State restore restored 0
        Assert-State verify restored 0
    }
}
