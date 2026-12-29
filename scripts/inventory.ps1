param([Parameter(Mandatory)][ValidatePattern('^[a-z0-9-]+$')][string]$Tag)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong guest'}
$out=(New-Item -Type Directory "$PSScriptRoot\$Tag").FullName
Start-Transcript "$out\inventory.log"
Get-CimInstance Win32_Service | Select-Object Name,StartMode,State,PathName | Export-Csv "$out\services.csv" -NoTypeInformation -Encoding UTF8
Get-CimInstance Win32_StartupCommand | Select-Object Name,Command,Location | Export-Csv "$out\startup.csv" -NoTypeInformation -Encoding UTF8
Get-ScheduledTask | Select-Object TaskName,TaskPath,State,@{n='actions';e={$_.Actions | Select-Object Execute,Arguments,ClassId | ConvertTo-Json -Compress}} | Export-Csv "$out\tasks.csv" -NoTypeInformation -Encoding UTF8
foreach ($hive in 'HKLM','HKCU') {
    foreach ($bits in 32,64) {
        foreach ($key in 'Classes','Kingsoft','RegisteredApplications','Microsoft\Windows\CurrentVersion\Run','Microsoft\Windows\CurrentVersion\Uninstall','Microsoft\Windows\CurrentVersion\Explorer\FileExts','Microsoft\Windows\CurrentVersion\Shell Extensions') {
            $leaf=Split-Path $key -Leaf
            $p=Start-Process reg.exe -ArgumentList "export ""$hive\SOFTWARE\$key"" ""$out\$hive-$bits-$leaf.reg"" /reg:$bits" -WindowStyle Hidden -PassThru -Wait
            $LASTEXITCODE=$p.ExitCode
            if ($key -eq 'Classes' -and $p.ExitCode) {throw "Failed to export $hive Classes"}
            "$hive-$bits $key exit $LASTEXITCODE"
        }
    }
}
$roots=@($env:ProgramFiles,${env:ProgramFiles(x86)},$env:ProgramData,$env:APPDATA,$env:LOCALAPPDATA,$env:PUBLIC,"$env:USERPROFILE\Desktop")
function Get-Tree($path) {
    foreach ($item in Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue) {
        $item
        if ($item.PSIsContainer -and !($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {Get-Tree $item.FullName}
    }
}
$roots | ForEach-Object {Get-Tree $_} | Select-Object FullName,Length,Attributes,LastWriteTimeUtc | Export-Csv "$out\files.csv" -NoTypeInformation -Encoding UTF8
Get-Process | Select-Object Id,Name,Path,SessionId | Export-Csv "$out\process.csv" -NoTypeInformation -Encoding UTF8
Stop-Transcript

