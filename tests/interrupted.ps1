# Guest only. Simulate an interruption by keeping one component open for reading.
param([string]$Profile='minimal.json')
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong guest'}
Set-Location $PSScriptRoot
$rule=Get-Content $Profile -Raw | ConvertFrom-Json
$path=($rule.groups | Where-Object id -eq 'dictionaries').files[-1].path
if ($path -notmatch '^WPS Office\\12\.2\.0\.23196\\office6\\dicts\\' -or $path.Contains('..')) {throw 'Unexpected target'}
$handle=[IO.File]::OpenRead("$env:LOCALAPPDATA\Kingsoft\$path")
try {
    $failed=$false
    try {./trim.ps1 apply $Profile files.csv} catch {
        if ($_.Exception.GetBaseException() -isnot [IO.IOException]) {throw}
        $failed=$true
        'Observed sharing violation'
    }
    if (!$failed) {throw 'Expected failure'}
} finally {$handle.Dispose()}
./trim.ps1 restore $Profile files.csv
