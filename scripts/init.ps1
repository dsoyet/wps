$ErrorActionPreference='Stop'
if (!(Test-Path "$env:SystemDrive\Lab\lab.pub")) {throw 'Wrong guest'}
Start-Transcript "$PSScriptRoot\init.log"
$dir="$env:ProgramData\ssh"
New-Item -Type Directory $dir -Force | Out-Null
Copy-Item "$PSScriptRoot\lab.pub" "$dir\administrators_authorized_keys"
icacls.exe "$dir\administrators_authorized_keys" /inheritance:r /grant '*S-1-5-18:F' '*S-1-5-32-544:F'
@"
PasswordAuthentication no
AllowUsers administrator
AuthorizedKeysFile __PROGRAMDATA__/ssh/administrators_authorized_keys
Subsystem sftp sftp-server.exe
"@ | Set-Content "$dir\sshd_config" -Encoding ascii
Set-Service sshd -StartupType Automatic
New-NetFirewallRule -Name LabSSH -DisplayName LabSSH -Direction Inbound -Action Allow -Protocol TCP -LocalPort 22 -RemoteAddress 10.0.2.2
Stop-Transcript
