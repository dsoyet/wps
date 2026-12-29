$ErrorActionPreference='Stop'
$session=(Get-Process -Id $PID).SessionId
if (!$session -or $env:COMPUTERNAME -ne 'WPS-LAB') {throw 'Wrong session'}
Start-Transcript "$PSScriptRoot\smoke.log"
Add-Type -AssemblyName System.Windows.Forms
$form=New-Object Windows.Forms.Form
$form.Text='WPS lab desktop test'
$form.TopMost=$true
$field=New-Object Windows.Forms.TextBox
$field.Dock='Fill'
$field.Multiline=$true
$form.Controls.Add($field)
$form.Show()
$form.Activate()
$field.Focus()
[Windows.Forms.Application]::DoEvents()
[Windows.Forms.Clipboard]::SetText('Offline 本地 23196')
[Windows.Forms.SendKeys]::SendWait('^v')
[Windows.Forms.Application]::DoEvents()
Start-Sleep 1
$screen=[Windows.Forms.Screen]::PrimaryScreen.Bounds
$bmp=New-Object Drawing.Bitmap($screen.Width,$screen.Height)
$g=[Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen(0,0,0,0,$screen.Size)
$bmp.Save("$PSScriptRoot\smoke.png")
$tcp=New-Object Net.Sockets.TcpClient
try {$connected=$tcp.ConnectAsync('1.1.1.1',443).Wait(3000)} catch {$connected=$false}
$tcp.Dispose()
@{session=$session; text=$field.Text; dpi=$g.DpiX; width=$screen.Width; height=$screen.Height; outbound=$connected; printers=@(Get-Printer | Select-Object -ExpandProperty Name); fonts=@((New-Object Drawing.Text.InstalledFontCollection).Families.Name); build=[Environment]::OSVersion.Version.ToString()} | ConvertTo-Json | Set-Content smoke.json -Encoding UTF8
$form.Close()
Stop-Transcript
