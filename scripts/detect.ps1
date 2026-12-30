# Administrator observer in the disposable guest. Never launch the subject here.
param(
 [Parameter(Mandatory)][string]$Candidate,
 [Parameter(Mandatory)][ValidateSet('begin','snapshot','end')][string]$Phase,
 [Parameter(Mandatory)][string]$Output,
 [Parameter(Mandatory)][string]$User,
 [ValidatePattern('^[a-z0-9-]+$')][string]$Label='run',
 [switch]$Attach,
 [switch]$FileStatus
)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path C:\Lab\lab.pub)) {throw 'Wrong guest'}
if ($Candidate -notmatch '^[A-Za-z]:\\' -or $Output -notmatch '^[A-Za-z]:\\') {throw 'Expected absolute local paths'}
if ($Attach -and $Phase -ne 'begin') {throw 'Attach is for a prestarted trace at begin'}
if ($FileStatus -and ($Attach -or $Phase -ne 'begin')) {throw 'Use FileStatus when starting a new trace'}
$sid=(Get-LocalUser -Name $User).SID.Value
$hive="Registry::HKEY_USERS\$sid"
if (!(Test-Path $hive)) {throw 'Sign in the test user first'}
$homeDir=(Get-ItemProperty "HKLM:\Software\Microsoft\Windows NT\CurrentVersion\ProfileList\$sid").ProfileImagePath
$dir=[IO.Path]::GetFullPath($Output)
$prefix="$dir\$Label-$Phase"
if (Test-Path "$prefix.json") {throw 'Choose a fresh label or output directory'}
if ($Phase -ne 'begin') {
    $start=Get-Item "$dir\*-begin.json"
    if (@($start).Count -ne 1) {throw 'Expected one begin snapshot'}
    $initial=Get-Content $start.FullName -Raw | ConvertFrom-Json
    if ($initial.user -ne $User -or $initial.candidate -ne $Candidate) {throw 'Mismatched observation'}
}
function Invoke-Trace {
    & logman.exe @args
    if ($LASTEXITCODE) {throw 'Trace operation failed'}
}
if ($Phase -eq 'begin' -and $Attach) {
    Invoke-Trace query PortableAudit -ets | Out-Null
} elseif ($Phase -eq 'begin') {
    New-Item -ItemType Directory $dir | Out-Null
    @(
        'Microsoft-Windows-Kernel-Process 0x50'
        $(if ($FileStatus) {'Microsoft-Windows-Kernel-File 0x1ed0'} else {'Microsoft-Windows-Kernel-File 0x1e90'})
        'Microsoft-Windows-Kernel-Registry 0x7300'
        'Microsoft-Windows-Kernel-Network'
        'Microsoft-Windows-Winsock-AFD'
        'Microsoft-Windows-DNS-Client'
        'Microsoft-Windows-Services'
        'Microsoft-Windows-RPC 0x0 4'
        'Microsoft-Windows-TaskScheduler'
    ) | Set-Content "$dir\providers.txt" -Encoding ASCII
    Invoke-Trace create trace PortableAudit -ets -o "$dir\events.etl" -bs 128 -nb 64 256 -max 1536 -f bin -pf "$dir\providers.txt"
}
$now=[datetime]::UtcNow
$probe=$null
if ($Phase -ne 'snapshot') {
    $client=New-Object Net.Sockets.TcpClient
    try {$probe=$client.ConnectAsync('1.1.1.1',443).Wait(5000) -and $client.Connected}
    catch {$probe=$false}
    finally {$client.Dispose()}
}
$cv=Get-ItemProperty 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion'
$office="$hive\Software\Kingsoft\Office\6.0"
$common=Get-ItemProperty "$office\Common" -ErrorAction SilentlyContinue
$plugins=Get-ItemProperty "$office\plugins\kpluginmgr" -ErrorAction SilentlyContinue
$update=Get-ItemProperty "$office\Common\updateinfo" -ErrorAction SilentlyContinue
$version=(Get-Item "$Candidate\office6\wps.exe" -ErrorAction SilentlyContinue).VersionInfo.FileVersion
[ordered]@{
    utc=$now.ToString('o'); build="$($cv.CurrentBuild).$($cv.UBR)"; user=$User
    adminMember=($sid -in (Get-LocalGroupMember -SID S-1-5-32-544).SID.Value)
    observer=$PID; tcp443=$probe; candidate=$Candidate; version=$version
    forceUpdateOnStart=$update.ForceUpdateOnStart
    modopsend=$common.modopsend; disableGlobalInfoCollect=$common.disableGlobalInfoCollect
    forBiddenHost=$plugins.forBiddenHost; index=(Test-Path "$office\plugins\plgindex")
    pool=@(Get-ChildItem "$homeDir\AppData\Roaming\Kingsoft\wps\addons\pool" -Force -File -Recurse -ErrorAction SilentlyContinue).Count
} | ConvertTo-Json | Set-Content "$prefix.json" -Encoding UTF8
Get-CimInstance Win32_Process | Select-Object ProcessId,ParentProcessId,ExecutablePath,CreationDate | Export-Csv "$prefix-process.csv" -NoTypeInformation
Get-ChildItem HKLM:\SYSTEM\CurrentControlSet\Services | ForEach-Object {
    $key=$_
    [pscustomobject]@{Name=$key.PSChildName; Image=$key.GetValue('ImagePath'); Start=$key.GetValue('Start'); Type=$key.GetValue('Type')}
} | Export-Csv "$prefix-services.csv" -NoTypeInformation
Get-Service | Select-Object Name,Status | Export-Csv "$prefix-state.csv" -NoTypeInformation
Get-ScheduledTask | Select-Object TaskPath,TaskName,State,@{n='Commands';e={$_.Actions | Select-Object Execute,Arguments,ClassId | ConvertTo-Json -Compress}} | Export-Csv "$prefix-tasks.csv" -NoTypeInformation
$keys=foreach ($base in $hive,'HKLM:') {
    foreach ($view in 'Software','Software\WOW6432Node') {
        foreach ($key in 'Run','RunOnce','Policies\Explorer\Run') {
            Get-Item "$base\$view\Microsoft\Windows\CurrentVersion\$key" -ErrorAction SilentlyContinue
        }
        $vendor="$base\$view\Kingsoft"
        if (Test-Path $vendor) {Get-Item $vendor; Get-ChildItem $vendor -Recurse}
    }
}
$keys | ForEach-Object {
    $key=$_
    foreach ($n in $key.GetValueNames()) {
        $v=if ($key.Name -notmatch '\\Kingsoft(\\|$)') {$key.GetValue($n)}
        [pscustomobject]@{Path=$key.Name; Name=$n; Kind=$key.GetValueKind($n); Command=$v}
    }
} | Export-Csv "$prefix-reg.csv" -NoTypeInformation -Encoding UTF8
$paths=@($Candidate,"$homeDir\AppData\Local\Kingsoft","$homeDir\AppData\Roaming\Kingsoft",
    "$homeDir\AppData\LocalLow\Kingsoft","$env:ProgramData\Kingsoft","$env:ProgramFiles\Kingsoft",
    "${env:ProgramFiles(x86)}\Kingsoft","$homeDir\AppData\Local\Temp",
    "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Startup",
    "$homeDir\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup")
foreach ($path in $paths) {
    if (!(Test-Path -LiteralPath $path)) {continue}
    Get-ChildItem -LiteralPath $path -File -Force -Recurse -ErrorAction Continue | ForEach-Object {
        $hash=if ($path -eq $Candidate) {(Get-FileHash -LiteralPath $_.FullName).Hash}
        elseif ($_.FullName -match '\\Kingsoft\\|\.(exe|dll|ocx|com|sys|vbs|js|ps1|cmd|bat|cab|msi|zip)$' -and
                !($_.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            # Transient files may disappear or be locked between enumeration and hashing.
            try {(Get-FileHash -LiteralPath $_.FullName -ErrorAction Stop).Hash} catch {$null}
        }
        [pscustomobject]@{Path=$_.FullName; Bytes=$_.Length; SHA256=$hash; Version=if ($hash -and $_.Extension -in '.exe','.dll') {$_.VersionInfo.FileVersion}; Modified=$_.LastWriteTimeUtc.Ticks}
    } | Export-Csv "$prefix-files.csv" -Append -NoTypeInformation -Encoding UTF8
}
# Separate live sampling from ETW image events. A process or module can exit during a scan.
# Enumerate from a 32-bit process. The 64-bit view alone misses x86 editor DLLs.
$live=& "$env:SystemRoot\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command {
    $ProgressPreference="SilentlyContinue"
    Get-Process -Name wps,et,wpp -ErrorAction SilentlyContinue | ForEach-Object {
        $process=$_
        try {
            foreach ($item in $process.Modules) {
                [pscustomobject]@{PID=$process.Id; HostName=$process.ProcessName; Path=$item.FileName}
            }
        } catch {Write-Warning "Could not enumerate PID $($process.Id)"}
    }
    exit 0
}
if ($LASTEXITCODE) {throw 'Live module scan failed'}
# WOW64 may report a redirected System32 path. Keep OS attribution in ETW.
$live | Where-Object {
    !$_.Path.StartsWith("$Candidate\",[StringComparison]::OrdinalIgnoreCase) -and
    $_.Path -notmatch '^C:\\Windows\\(System32|SysWOW64|WinSxS|Fonts)\\'
} | Group-Object Path | ForEach-Object {
    $name=$_.Name
    $hash=$version=$null
    if ($name -match '^C:\\' -and $name -notmatch ':.*:') {
        try {
            $hash=(Get-FileHash -LiteralPath $name).Hash
            $version=(Get-Item -LiteralPath $name).VersionInfo.FileVersion
        } catch {Write-Warning "Could not inspect $name"}
    }
    [pscustomobject]@{Path=$name; SHA256=$hash; Version=$version; Hosts=($_.Group.HostName | Sort-Object -Unique) -join ','}
} | Export-Csv "$prefix-images.csv" -NoTypeInformation -Encoding UTF8
if ($Phase -eq 'end') {
    Invoke-Trace query PortableAudit -ets | Out-File "$dir\session.txt"
    Invoke-Trace stop PortableAudit -ets
    Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Service Control Manager'} -ErrorAction SilentlyContinue |
        Select-Object TimeCreated,Id,Message | Export-Csv "$dir\scm.csv" -NoTypeInformation -Encoding UTF8
}
