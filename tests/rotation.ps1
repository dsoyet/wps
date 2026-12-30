# Run on the disposable Reader account after a real config database rotation and normal exit.
param([string]$Entry='C:\Guard30\start-pinned.ps1', [string]$Candidate='C:\Suite')
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or $env:USERNAME -ne 'Reader' -or
    !(Test-Path -LiteralPath C:\Lab\lab.pub) -or
    (Get-Process -Name wps,et,wpp -ErrorAction SilentlyContinue)) {throw 'Expected an idle test desktop'}
$root="$env:APPDATA\Kingsoft"
$folder="$root\office6\kccsdkbak\bak~"
if (!(Test-Path -LiteralPath "$folder\mdbx.dat" -PathType Leaf)) {throw 'Missing rotated database'}
function Test-Check([string]$Reason) {
    $ErrorActionPreference='Continue' # Windows PowerShell surfaces child stderr as ErrorRecord.
    $output=& "$PSHOME\powershell.exe" -NoProfile -File $Entry -Candidate $Candidate 2>&1
    $ErrorActionPreference='Stop'
    if ($Reason) {
        if ($LASTEXITCODE -ne 1 -or ($output -join ' ') -notmatch $Reason) {throw "Expected refusal $Reason"}
        "Refused: $Reason"
    } elseif ($LASTEXITCODE -or ($output | ConvertFrom-Json).result -ne 'verified') {
        throw "Expected normal preflight $output"
    } else {"Verified"}
}
Test-Check
$extra="$folder\extra.txt"
$pool="$root\wps\addons\pool"
if ((Test-Path -LiteralPath $extra) -or (Test-Path -LiteralPath $pool)) {throw 'Unexpected existing fixture'}
New-Item $extra -ItemType File -Value 'test' | Out-Null
try {Test-Check 'Unexpected external file'} finally {[IO.File]::Delete($extra)}
New-Item $pool -ItemType Directory | Out-Null
try {Test-Check 'Unexpected plugin directory'} finally {[IO.Directory]::Delete($pool)}
Test-Check
