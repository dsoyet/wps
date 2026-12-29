param([string]$Candidate,[string]$Guard)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Get-Process -Id $PID).SessionId -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong session'}
if ($Guard -and !$Candidate) {throw 'Guard requires a candidate directory'}
Set-Location $PSScriptRoot
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System.Runtime.InteropServices;
public class LabInput {
 [DllImport("user32.dll")] public static extern void mouse_event(uint flags,uint dx,uint dy,uint data, System.UIntPtr extra);
 [DllImport("user32.dll")] public static extern bool SetCursorPos(int x,int y);
 [DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] public static extern int GetWindowText(System.IntPtr hwnd,System.Text.StringBuilder text,int count);
}
"@
# Keep one writer open so Windows PowerShell readers can tail the log
# without racing Add-Content for an exclusive handle on each GUI step.
$log=[IO.StreamWriter]::new("$PSScriptRoot\gui.log",$true,[Text.Encoding]::UTF8)
$log.AutoFlush=$true
try {
$until=(Get-Date).AddMinutes(30)
while ((Get-Date) -lt $until) {
    if (!(Test-Path steps.json)) {Start-Sleep -Milliseconds 200; continue}
    Move-Item steps.json current.json -Force
    $request=Get-Content current.json -Raw -Encoding UTF8 | ConvertFrom-Json
    $i=0
    try {
        foreach ($step in $request.steps) {
            $i++
            $title=New-Object Text.StringBuilder 512
            [void][LabInput]::GetWindowText([LabInput]::GetForegroundWindow(),$title,512)
            $log.WriteLine("$(Get-Date -Format o) $($request.id) $i $title $step")
            $op,$value=$step -split ' ',2
            switch ($op) {
                expect {
                    $deadline=[DateTime]::UtcNow.AddSeconds(12)
                    while (!$title.ToString().Contains($value)) {
                        if ([DateTime]::UtcNow -ge $deadline) {throw "Expected foreground window: $value, got '$title'"}
                        Start-Sleep -Milliseconds 200
                        [void]$title.Clear()
                        [void][LabInput]::GetWindowText([LabInput]::GetForegroundWindow(),$title,512)
                    }
                    $log.WriteLine("matched $title")
                }
                printed {
                    if ($value -notin 'writer.pdf','sheet.pdf','slides.pdf') {throw 'Unexpected print target'}
                    if (!(Test-Path $value -PathType Leaf) -or !(Get-Item $value).Length) {throw "Missing output $value"}
                }
                wait {Start-Sleep -Milliseconds ([int]$value)}
                key {[Windows.Forms.SendKeys]::SendWait($value)}
                paste {[Windows.Forms.Clipboard]::SetText($value); [Windows.Forms.SendKeys]::SendWait('^v')}
                click {
                    $x,$y=$value.Split(',')
                    [void][LabInput]::SetCursorPos([int]$x,[int]$y)
                    Start-Sleep -Milliseconds 150
                    [LabInput]::mouse_event(2,0,0,0,[UIntPtr]::Zero)
                    [LabInput]::mouse_event(4,0,0,0,[UIntPtr]::Zero)
                }
                double {
                    $x,$y=$value.Split(',')
                    [void][LabInput]::SetCursorPos([int]$x,[int]$y)
                    Start-Sleep -Milliseconds 200
                    foreach ($n in 1,2) {
                        [LabInput]::mouse_event(2,0,0,0,[UIntPtr]::Zero)
                        [LabInput]::mouse_event(4,0,0,0,[UIntPtr]::Zero)
                        Start-Sleep -Milliseconds 80
                    }
                }
                select {
                    if ($value -notmatch '^[a-z0-9-]+\.(docx?|xlsx?|pptx?)$') {throw 'Unexpected document'}
                    Start-Process explorer.exe -ArgumentList "/select,$PSScriptRoot\$value"
                }
                open {
                    if (!$Candidate) {Start-Process -FilePath $value}
                    else {
                        if ($value -notmatch '^[a-z0-9-]+\.(docx?|xlsx?|pptx?)$') {throw 'Unexpected document'}
                        $app=switch -Regex ($value) { '\.docx?$' {'wps'} '\.xlsx?$' {'et'} '\.pptx?$' {'wpp'} }
                        if ($Guard) {
                            & $Guard -Candidate $Candidate -Editor $app -Document "$PSScriptRoot\$value" -LocalSettings |
                                ForEach-Object {$log.WriteLine($_)}
                        } else {& "$Candidate\start-editor.ps1" $app "$PSScriptRoot\$value" -LocalSettings}
                    }
                }
                shot {
                    $screen=[Windows.Forms.Screen]::PrimaryScreen.Bounds
                    $bmp=New-Object Drawing.Bitmap($screen.Width,$screen.Height)
                    $g=[Drawing.Graphics]::FromImage($bmp)
                    $g.CopyFromScreen(0,0,0,0,$screen.Size)
                    $bmp.Save("$PSScriptRoot\$value.png",[Drawing.Imaging.ImageFormat]::Png)
                    $g.Dispose()
                    $bmp.Dispose()
                }
                quit {return}
                default {throw "Unknown operation $op"}
            }
            Start-Sleep -Milliseconds 350
        }
        $log.WriteLine("$($request.id) done")
    } catch {$log.WriteLine("$($request.id) $i $_")}
}
} finally {$log.Dispose()}
