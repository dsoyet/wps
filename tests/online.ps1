param([switch]$Cycle,[switch]$Offline)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Get-Process -Id $PID).SessionId) {throw 'Wrong guest'}
if ($Cycle -and $Offline) {throw 'Select one phase'}
Set-Location $PSScriptRoot
$phase=if ($Offline) {'offline'} elseif ($Cycle) {'cycle'} else {'online'}
Start-Transcript "$phase.log"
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
function Get-State {
    $background=@(Get-Process | Where-Object Path -like '*\Kingsoft\*' | Select-Object -ExpandProperty Name)
    $pool="$env:APPDATA\Kingsoft\wps\addons\pool"
    $files=@(if (Test-Path $pool) {Get-ChildItem $pool -Recurse -File -Force})
    $root="$env:LOCALAPPDATA\Kingsoft\WPS Office\12.2.0.23196"
    $hashes=[ordered]@{}
    foreach ($path in 'office6\addons\kdcsdk\kdcsdk.dll','office6\cfgs\setup.cfg','utility\installfilelist.dat') {
        $hashes[(Split-Path $path -Leaf)]=if (Test-Path "$root\$path") {(Get-FileHash "$root\$path").Hash}
    }
    $tasks=@(Get-ScheduledTask -TaskPath '\' | Where-Object TaskName -match '^Wps(External_|UpdateTask_|WakeWnsLogonTask$)')
    try {$verify=./trim.ps1 verify $profileFile files.csv | ConvertFrom-Json}
    catch {
        Write-Host "verify: $_"
        $verify=if ($_ -like '*Unverified external WPS plugins*') {'pool rejected'} else {'rejected'}
    }
    [ordered]@{
        disableGlobalInfoCollect=(Get-ItemPropertyValue 'HKCU:\Software\Kingsoft\Office\6.0\Common' disableGlobalInfoCollect -ErrorAction SilentlyContinue)
        background=$background
        index=(Test-Path 'HKCU:\Software\Kingsoft\Office\6.0\plugins\plgindex')
        hostPolicy=(Get-ItemPropertyValue 'HKCU:\Software\Kingsoft\Office\6.0\plugins\kpluginmgr' forBiddenHost -ErrorAction SilentlyContinue)
        poolFiles=$files.Count
        poolBytes=[long]($files | Measure-Object Length -Sum).Sum
        tasks=$tasks.Count
        disabled=@($tasks | Where-Object State -eq Disabled).Count
        sha256=$hashes
        verify=$verify
    }
}
function Send-Key($keys) {
    $title=New-Object Text.StringBuilder 512
    # Shell activation can leave the document behind the desktop on Win11.
    # Never send input until both the document and owning process match.
    $deadline=[DateTime]::UtcNow.AddSeconds(30)
    do {
        [void]$title.Clear()
        $window=[Foreground]::GetForegroundWindow()
        [void][Foreground]::GetWindowText($window,$title,512)
        if ($title.ToString() -like '*cycle.docx*') {
            $owner=0
            [void][Foreground]::GetWindowThreadProcessId($window,[ref]$owner)
            $bin="$env:LOCALAPPDATA\Kingsoft\WPS Office\12.2.0.23196\office6\wps.exe"
            if ((Get-Process -Id $owner).Path -ne $bin) {throw 'Unexpected Writer process'}
            if ([Foreground]::GetForegroundWindow() -eq $window) {break}
        }
        if ([DateTime]::UtcNow -ge $deadline) {throw "Unexpected window: $title"}
        [void](New-Object -ComObject WScript.Shell).AppActivate('cycle.docx - WPS Office')
        Start-Sleep -Milliseconds 500
    } while ($true)
    [Windows.Forms.SendKeys]::SendWait($keys)
    Start-Sleep -Milliseconds 400
}
function Invoke-Writer($step) {
    Start-Process "$PSScriptRoot\cycle.docx"
    Start-Sleep 14
    Save-Screen $step
    & "$env:SystemRoot\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -File modules.ps1 $step
    if ($LASTEXITCODE) {throw 'Module snapshot failed'}
    $modules=Import-Csv "$step.csv" -Encoding UTF8
    if (!($modules | Where-Object name -eq wps)) {throw 'Missing Writer snapshot'}
    $loads=foreach ($m in $modules) {
        if ($m.path -match '\\addons\\pool\\' -or $m.module -match '^(kdcsdk|kpluginconfigcenter|kaccountsdk|kqingdlg|ksmartspellcheck|officespace|kdocreminder|kpluginrunner|libcef|jscefservice|koperationstrategy|ksharedoc|kcopilotentry)\.dll$') {
            "$($m.name) $($m.path -replace '^.*?\\Kingsoft\\','')"
        }
    }
    $report[$step]=[ordered]@{loads=@($loads | Sort-Object -Unique)}
    $marker='Cycle 23196'
    if ($step -eq 'edit') {
        Send-Key '^{END}'
        [Windows.Forms.Clipboard]::SetText($marker)
        Send-Key '^v'
        Send-Key '^s'
        Start-Sleep 1
    } else {
        [Windows.Forms.Clipboard]::Clear()
        Send-Key '^a'
        Send-Key '^c'
        $report[$step].readBack=[Windows.Forms.Clipboard]::GetText().Contains($marker)
        Send-Key '{ESC}'
    }
    Send-Key '%{F4}'
    Start-Sleep 15
    Save-Screen "$step-exit"
    $report[$step].exit=Get-State
    if ($step -ne 'edit' -and !$report[$step].readBack) {throw 'Missing edit after reopen'}
}
$policy='{0CCE9226-69AE-11D9-BED3-505054503030}'
$report=$null
$restore=$false
try {
    if ($Cycle -or $Offline) {
        Add-Type @"
using System.Runtime.InteropServices;
public class Foreground {
 [DllImport("user32.dll")] public static extern int GetWindowThreadProcessId(System.IntPtr hwnd, out int owner);
 [DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] public static extern int GetWindowText(System.IntPtr hwnd,System.Text.StringBuilder text,int count);
}
"@
        $profileFile=if (Test-Path minimal-local-v2.json) {'minimal-local-v2.json'} elseif (Test-Path minimal-local.json) {'minimal-local.json'} elseif (Test-Path compact.json) {'compact.json'} elseif (Test-Path deep.json) {'deep.json'} elseif (Test-Path local.json) {'local.json'} else {'minimal.json'}
        $report=[ordered]@{phase=$phase;profile=$profileFile;complete=$false}
        $report.before=Get-State
        if ($Offline) {
            Invoke-Writer reboot
            $report.complete=$true
            return
        }
        [IO.File]::Copy("$PSScriptRoot\form.docx","$PSScriptRoot\cycle.docx")
    }
    auditpol.exe /backup /file:audit.csv
    if ($LASTEXITCODE) {throw 'No audit backup'}
    $restore=$true
    auditpol.exe /set /subcategory:$policy /success:enable /failure:enable
    if ($LASTEXITCODE) {throw 'No connection audit'}
    $t=Get-Date
    $net=New-Object Net.Sockets.TcpClient
    try {
        $net.Connect('1.1.1.1',443)
        "outbound $($net.Connected)"
        if ($Cycle) {$report.outbound=$net.Connected}
    } finally {$net.Dispose()}
    if ($Cycle) {
        Invoke-Writer edit
        Invoke-Writer reopen
    } else {
        Start-Process "$PSScriptRoot\form.docx"
        Start-Sleep 14
        Save-Screen online
        [Windows.Forms.SendKeys]::SendWait('%{F4}')
        Start-Sleep 15
        Save-Screen exit
        Get-Process | Where-Object Path -like '*Kingsoft*' | Format-Table Name,Id,CPU
    }
    $events=Get-WinEvent -FilterHashtable @{LogName='Security';Id=5156,5157;StartTime=$t} | ForEach-Object {
        $p=$_.Properties.Value
        if ($p[1] -match '\\kingsoft\\' -or $p[5] -eq '1.1.1.1') {
            [pscustomobject]@{time=$_.TimeCreated;event=$_.Id;exe=Split-Path $p[1] -Leaf;localPort=$p[4];ip=$p[5];port=$p[6];protocol=$p[7]}
        }
    }
    $events | Export-Csv online.csv -Encoding UTF8 -NoTypeInformation
    if ($Cycle) {
        $report.audit=@($events | Group-Object event,exe | Select-Object Name,Count)
        if (!($events | Where-Object {$_.event -eq 5156 -and $_.ip -eq '1.1.1.1'})) {throw 'Missing probe audit'}
        $report.complete=$true
    }
} finally {
    if ($restore) {
        auditpol.exe /restore /file:audit.csv
        if ($LASTEXITCODE) {throw 'Audit restore failed'}
    }
    if ($report) {$report | ConvertTo-Json -Depth 8 | Set-Content "$phase.json" -Encoding UTF8}
    Stop-Transcript
}
