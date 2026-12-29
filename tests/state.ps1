param([ValidateSet('fresh','settled','recover')][string]$Phase,[switch]$Local,[switch]$Deep,[switch]$Compact,[switch]$MinimalLocal,[switch]$MinimalLocalV2)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong guest'}
Set-Location $PSScriptRoot
if (([int]$Local.IsPresent + [int]$Deep.IsPresent + [int]$Compact.IsPresent + [int]$MinimalLocal.IsPresent + [int]$MinimalLocalV2.IsPresent) -gt 1) {throw 'Select one profile'}
$profileFile=if ($MinimalLocalV2) {'minimal-local-v2.json'} elseif ($MinimalLocal) {'minimal-local.json'} elseif ($Compact) {'compact.json'} elseif ($Deep) {'deep.json'} elseif ($Local) {'local.json'} else {'minimal.json'}
$count=if ($Compact) {1356} elseif ($Deep) {575} elseif ($Local) {161} else {97}
$ribbons=if ($Compact) {9} elseif ($Deep) {4} else {0}
$operations=$count+4+$ribbons+[int]($Deep -or $Compact)
if ($MinimalLocal) {
    $count=1818
    $ribbons=16
    $operations=2036
}
if ($MinimalLocalV2) {
    $count=1868
    $ribbons=24
    # Explorer can cache a subset of the WPS ProgIDs. Their exact preimage
    # is backed up separately and verified by Invoke-AppRules.
    # Windows 11 also owns the class and OpenWith value for emf, ico and wdp.
    $operations=if ([Environment]::OSVersion.Version.Build -eq 26300) {2100} else {2094}
}
function Assert-State($mode,$expected,$changes) {
    $row=./trim.ps1 $mode $profileFile files.csv | ConvertFrom-Json
    $row | ConvertTo-Json -Compress | Tee-Object -FilePath "$PSScriptRoot\$Phase.txt" -Append
    if ($MinimalLocalV2 -and $changes) {
        $zip=[IO.Compression.ZipFile]::OpenRead("$env:LOCALAPPDATA\WPS-Lab-12.2.0.23196\apps.zip")
        try {
            $reader=[IO.StreamReader]::new($zip.GetEntry('state.json').Open())
            try {$changes+=($reader.ReadToEnd() | ConvertFrom-Json).explorer.Count} finally {$reader.Dispose()}
        } finally {$zip.Dispose()}
    }
    if ($row.state -ne $expected -or $row.changes -ne $changes) {throw "Unexpected $mode result"}
}
switch ($Phase) {
    fresh {
        if (!(Select-String 'Installer exit 0' install.log)) {throw 'Installer did not complete'}
        $plan=./trim.ps1 plan $profileFile files.csv | ConvertFrom-Json
        if ($plan.mode -ne 'dry-run' -or $plan.groups.files.Count -ne $count -or $plan.tasks.Count -ne 4 -or $plan.tabs.Count -ne $ribbons -or (Test-Path "$env:LOCALAPPDATA\WPS-Lab-12.2.0.23196")) {throw 'Unexpected plan or side effect'}
        "plan $count files 4 tasks" | Out-File fresh.txt
        Assert-State apply trimmed $operations
        Assert-State apply trimmed 0
    }
    settled {Assert-State verify trimmed 0}
    recover {
        Assert-State verify trimmed 0
        Assert-State restore restored $operations
        Assert-State restore restored 0
        Assert-State verify restored 0
    }
}
