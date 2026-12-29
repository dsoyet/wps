# Keep this trust anchor outside the program tree. Obtain it from the trusted checkout.
param(
    [Parameter(Mandatory)][string]$Candidate,
    [ValidateSet('wps','et','wpp')][string]$Editor,
    [string]$Document,
    [switch]$LocalSettings
)
$ErrorActionPreference='Stop'
$worker="$PSScriptRoot\verify-portable.ps1"
$expected='F8159ED2B6E1E4464283E887B25D3245B1C72D611927DCD05D01F3748DE7AFCD'
if ([IO.File]::GetAttributes($worker) -band [IO.FileAttributes]::ReparsePoint) {throw "Reparse point: $worker"}
$actual=(Get-FileHash -LiteralPath $worker).Hash
if ($expected -ne $actual) {throw "$worker expected SHA256 $expected, got $actual"}
& $worker @PSBoundParameters
