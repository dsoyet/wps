param([Parameter(Mandatory)][string]$Installer,[switch]$Local,[switch]$Deep,[switch]$Compact,[switch]$MinimalLocal,[switch]$MinimalLocalV2)
$ErrorActionPreference='Stop'
& "$PSScriptRoot/check.ps1" $Installer
if ((Get-Item -LiteralPath $Installer).Name -ne 'WPSOffice_23196.exe') {throw 'Use the official installer filename'}
$lab="$PSScriptRoot/lab.ps1"
$files=@($Installer,'profiles/installer.json','profiles/files.csv','profiles/minimal.json',
'scripts/trim.ps1','scripts/gui.ps1','scripts/desktop.ps1','scripts/install.ps1','scripts/files.ps1',
'scripts/modules.ps1','tests/legacy.ps1','tests/interrupted.ps1','tests/online.ps1','tests/bench.ps1','tests/replay.ps1',
'tests/replay-rest.ps1','dist/fixtures/form.docx','dist/fixtures/mark.png','dist/fixtures/items.xlsx','dist/fixtures/review.pptx')
if (([int]$Local.IsPresent + [int]$Deep.IsPresent + [int]$Compact.IsPresent + [int]$MinimalLocal.IsPresent + [int]$MinimalLocalV2.IsPresent) -gt 1) {throw 'Select one profile'}
if ($MinimalLocalV2) {
    $files+=@('profiles/minimal-local-v2.json','profiles/m17.json','profiles/m18.json')
    $MinimalLocal=$true
}
if ($MinimalLocal) {
    $files+=@('profiles/minimal-local.json','profiles/home.json','profiles/apps.json','scripts/home.ps1','scripts/apps.ps1')
    $Compact=$true
}
if ($Compact) {$files+='profiles/compact.json'}
if ($Deep -or $Compact) {$files+=@('profiles/native.json','profiles/deep.json','tests/layout.ps1')}
if ($Local -or $Deep -or $Compact) {$files+=@('profiles/local.json','tests/state.ps1','tests/cycle.ps1','tests/offline.ps1','tests/filter.ps1')}
foreach ($file in $files) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) {throw "Missing $file"}
}
& $lab run -Command 'if (Test-Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Kingsoft Office") {throw "Already installed"}'
foreach ($file in $files) {& $lab put -File $file}
& $lab run -Command './desktop.ps1 install.ps1'
