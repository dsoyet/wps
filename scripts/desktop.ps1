param([ValidatePattern('^[a-z0-9-]+\.ps1$')][string]$Script)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong guest'}
$desktop=@(Get-Process explorer | Where-Object SessionId -gt 0 | Group-Object SessionId)
if ($desktop.Count -ne 1) {throw 'Expected one interactive desktop'}
$name='WPS-Lab-Desktop'
if ((Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue).State -eq 'Running') {throw 'Desktop busy'}
$principal=New-ScheduledTaskPrincipal -UserId ([Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive
$job=New-ScheduledTaskAction -Execute 'powershell.exe' -WorkingDirectory $PSScriptRoot -Argument "-NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File $PSScriptRoot\$Script"
Register-ScheduledTask -TaskName $name -Principal $principal -Action $job -Force | Out-Null
Start-ScheduledTask -TaskName $name
