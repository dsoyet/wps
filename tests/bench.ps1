$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Get-Process -Id $PID).SessionId) {throw 'Wrong desktop'}
Set-Location $PSScriptRoot
Start-Transcript bench.log -Append
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System.Runtime.InteropServices;
public class Foreground {
 [DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] public static extern int GetWindowText(System.IntPtr hwnd,System.Text.StringBuilder text,int count);
}
"@
function Get-Title {
    $name=New-Object Text.StringBuilder 512
    [void][Foreground]::GetWindowText([Foreground]::GetForegroundWindow(),$name,512)
    $name.ToString()
}
$bin=Join-Path $env:LOCALAPPDATA 'Kingsoft\WPS Office\12.2.0.23196\office6'
function Get-WpsProcesses {
    Get-Process | Where-Object Path -like "$bin\*"
}
function Send-Key($k) {[Windows.Forms.SendKeys]::SendWait($k)}
$order=@('wps form.docx','et items.xlsx','wpp review.pptx')
$rounds=3
if (Test-Path cold.txt) {
    $first=[int](Get-Content cold.txt)
    if ($first -notin 0,1,2) {throw 'Invalid editor order'}
    $rounds=1
    $order=0..2 | ForEach-Object {$order[($first+$_)%3]}
}
foreach ($item in $order) {
    $editor,$file=$item.Split(' ')
    $test=Join-Path $PSScriptRoot "bench-$file"
    if (!(Test-Path $test)) {Copy-Item $file $test}
    for ($trial=1;$trial -le $rounds;$trial++) {
        "$editor trial $trial"
        $start=@(Get-WpsProcesses).Name
        $timer=[Diagnostics.Stopwatch]::StartNew()
        Start-Process "$bin\$editor.exe" -ArgumentList ('"'+$test+'"')
        do {
            Start-Sleep -Milliseconds 200
            $window=(Get-Title) -like "*bench-$file*"
            if ($timer.Elapsed.TotalSeconds -gt 45) {throw "Document window timeout $file"}
        } until ($window)
        $windowMs=$timer.ElapsedMilliseconds
        Start-Sleep -Milliseconds 1000
        if ($editor -eq 'wpp') {Send-Key '{TAB}'}
        Send-Key '^a'
        Start-Sleep -Milliseconds 150
        [Windows.Forms.Clipboard]::Clear()
        Send-Key '^c'
        do {
            Start-Sleep -Milliseconds 100
            $formats=[Windows.Forms.Clipboard]::GetDataObject()
            if (!$formats -or !$formats.GetFormats().Length) {Send-Key '^a'; Start-Sleep -Milliseconds 250; Send-Key '^c'}
            if ($timer.Elapsed.TotalSeconds -gt 45) {throw "Selection timeout $file"}
        } until ($formats -and $formats.GetFormats().Length)
        $ready=$timer.ElapsedMilliseconds
        Send-Key '{ESC}'
        Start-Sleep 3
        $ps=@(Get-WpsProcesses)
        & "$env:SystemRoot\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -File modules.ps1 "mods-$editor-$trial"
        $row=[ordered]@{editor=$editor;trial=$trial;start=$start;windowMs=$windowMs;copyMs=$ready;formats=$formats.GetFormats();workingSet=($ps|Measure-Object WS -Sum).Sum;private=($ps|Measure-Object PM -Sum).Sum;processes=$ps.Name}
        $row | ConvertTo-Json -Compress | Add-Content bench.txt -Encoding UTF8
        if ((Get-Title) -notlike "*bench-$file*") {throw 'Unexpected window'}
        Send-Key '%{F4}'
        Start-Sleep 4
    }
}
Stop-Transcript
