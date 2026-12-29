$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Get-Process -Id $PID).SessionId) {throw 'Wrong guest'}
Set-Location $PSScriptRoot
Start-Transcript online.log
$policy='{0CCE9226-69AE-11D9-BED3-505054503030}'
auditpol.exe /backup /file:audit.csv
if ($LASTEXITCODE) {throw 'No audit backup'}
try {
    auditpol.exe /set /subcategory:$policy /success:enable /failure:enable
    if ($LASTEXITCODE) {throw 'No connection audit'}
    $t=Get-Date
    $net=New-Object Net.Sockets.TcpClient
    $net.Connect('1.1.1.1',443)
    "outbound $($net.Connected)"
    $net.Dispose()
    Start-Process "$PSScriptRoot\form.docx"
    Start-Sleep 14
    Add-Type -AssemblyName System.Windows.Forms
    function Save-Screen($name) {
        $size=[Windows.Forms.Screen]::PrimaryScreen.Bounds.Size
        $bmp=New-Object Drawing.Bitmap($size.Width,$size.Height)
        $g=[Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen(0,0,0,0,$size)
        $bmp.Save("$PSScriptRoot\$name.png",[Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose()
        $bmp.Dispose()
    }
    Save-Screen online
    [Windows.Forms.SendKeys]::SendWait('%{F4}')
    Start-Sleep 15
    Save-Screen exit
    Get-Process | Where-Object Path -like '*Kingsoft*' | Format-Table Name,Id,CPU
    Get-WinEvent -FilterHashtable @{LogName='Security';Id=5156,5157;StartTime=$t} | ForEach-Object {
        $p=$_.Properties.Value
        if ($p[1] -match '\\kingsoft\\' -or $p[5] -eq '1.1.1.1') {
            [pscustomobject]@{time=$_.TimeCreated;event=$_.Id;exe=Split-Path $p[1] -Leaf;localPort=$p[4];ip=$p[5];port=$p[6];protocol=$p[7]}
        }
    } | Export-Csv online.csv -Encoding UTF8 -NoTypeInformation
} finally {
    auditpol.exe /restore /file:audit.csv
    Stop-Transcript
}
