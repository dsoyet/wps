$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Get-Process -Id $PID).SessionId -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong session'}
Set-Location $PSScriptRoot
Start-Transcript install.log
$lock=Get-Content installer.json -Raw | ConvertFrom-Json
$file=Get-Item WPSOffice_23196.exe
if ((Get-FileHash $file.FullName).Hash -ne $lock.sha256 -or $file.VersionInfo.ProductVersion -ne $lock.version) {throw 'Installer mismatch'}
$p=Start-Process $file.FullName -ArgumentList '-S' -PassThru
$p.WaitForExit()
"Installer exit $($p.ExitCode)"
Stop-Transcript
exit $p.ExitCode
