# Disposable WPS-LAB overlay only. Never execute synthetic code.
param([switch]$V2)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or $env:USERNAME -ne 'Guard' -or
    !(Test-Path -LiteralPath 'C:\Guard\23196.tsv')) {throw 'Expected dedicated Guard account and test copy'}
$office='HKCU:\Software\Kingsoft\Office\6.0'
$common="$office\Common"
$mgr="$office\plugins\kpluginmgr"
$appPath='HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths\wpsupdate.exe'
$index="$office\plugins\plgindex"
$cache="$env:APPDATA\Kingsoft\office6\cache"
$pool="$env:APPDATA\Kingsoft\wps\addons\pool"
$png='C:\Suite\office6\StartScreenTile\ksolaunch\logo-small.png'
if ($V2) {$png='C:\Suite\office6\mui\default\resource\autoshape\sound.png'}
$extra='C:\Suite\extra-test.txt'
function Test-Guard([string]$Case,[string]$Expected,[string]$Path='C:\Suite') {
    $params=@('-Candidate',$Path,'-LocalSettings')
    if ($Expected) {$params+='-Editor','wps'}
    $process=Start-Process -FilePath "$PSHOME\powershell.exe" -ArgumentList (@('-NoProfile','-ExecutionPolicy','RemoteSigned','-File','C:\Checks\guard-copy\start-pinned.ps1')+$params) -NoNewWindow -Wait -PassThru -RedirectStandardOutput C:\Checks\out.txt -RedirectStandardError C:\Checks\err.txt
    $out=Get-Content C:\Checks\out.txt -Raw
    $err=(Get-Content C:\Checks\err.txt -Raw) -replace '[\r\n]',''
    if ($Expected) {
        if (!$process.ExitCode -or $err -notmatch $Expected -or ($Case -ne 'launcher' -and $err -notmatch 'refused')) {throw "$Case expected $Expected, got $out $err"}
    } elseif ($process.ExitCode -or ($out|ConvertFrom-Json).result -ne 'verified') {throw "$Case verification failed: $err"}
    if (Get-Process wps,et,wpp,wpsoffice,ksomisc,wpscenter,wpsupdate -ErrorAction SilentlyContinue) {throw 'Unexpected process'}
    [pscustomobject]@{case=$Case;expected=$Expected;exitCode=$process.ExitCode;passed=$true} | ConvertTo-Json -Compress
}
if ((Test-Path 'C:\Suite\office6\startup\test.txt') -or (Test-Path $pool) -or (Test-Path $appPath) -or (Test-Path $index) -or (Test-Path $extra) -or
    (Test-Path "$common\updateinfo") -or (Test-Path 'C:\Checks\linked') -or (Test-Path "$common\kdcinfoc\sdkpath")) {throw 'Need a fresh disposable test copy'}
$entry='C:\Checks\guard-copy'
if (Test-Path $entry) {throw 'Need a fresh test output directory'}
Copy-Item C:\Guard -Destination $entry -Recurse
Test-Guard initial
if ((Get-Content C:\Checks\out.txt -Raw) -notmatch '"absent"') {throw 'Missing update status'}
$worker="$entry\verify-portable.ps1"
[byte[]]$original=[IO.File]::ReadAllBytes($worker)
try {
    [IO.File]::AppendAllText($worker,[Environment]::NewLine+'# test')
    Test-Guard launcher 'expected SHA256'
} finally {[IO.File]::WriteAllBytes($worker,$original)}
$settings=(Get-ItemPropertyValue $mgr forBiddenHost)
if (!(Test-Path 'C:\Suite\office6\startup')) {New-Item 'C:\Suite\office6\startup' -ItemType Directory | Out-Null}
try {
    New-Item 'C:\Suite\office6\startup\test.txt' -ItemType File | Out-Null
    Test-Guard startup 'Unexpected file'
} finally {[IO.File]::Delete('C:\Suite\office6\startup\test.txt')}
try {
    New-Item "$common\updateinfo" | Out-Null
    Set-ItemProperty "$common\updateinfo" ForceUpdateOnStart 'true'
    Test-Guard requested
    if ((Get-ItemPropertyValue "$common\updateinfo" ForceUpdateOnStart) -cne 'true' -or
        (Get-Content C:\Checks\out.txt -Raw) -notmatch '"requested"') {throw 'Update request not preserved or reported'}
    try {
        New-Item $appPath -Force | Out-Null
        Test-Guard registered 'wpsupdate.exe'
    } finally {Remove-Item -LiteralPath $appPath}
    Set-ItemProperty "$common\updateinfo" ForceUpdateOnStart 'false'
    Test-Guard force 'ForceUpdateOnStart'
} finally {Remove-Item -LiteralPath "$common\updateinfo"}
try {
    New-Item 'C:\Checks\linked' -ItemType Junction -Target 'C:\Suite' | Out-Null
    Test-Guard reparse 'Reparse point' 'C:\Checks\linked'
} finally {[IO.Directory]::Delete('C:\Checks\linked')}
if ($V2) {
    $old='HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths\ksomisc.exe'
    if (Test-Path $old) {throw 'Unexpected maintenance registration'}
    try {
        New-Item $old -Force | Out-Null
        Test-Guard maintenance 'ksomisc.exe'
    } finally {Remove-Item -LiteralPath $old}
    $resource='C:\Suite\office6\wpsupdate_res.dll'
    if (Test-Path $resource) {throw 'Unexpected update resource'}
    try {
        New-Item $resource -ItemType File | Out-Null
        Test-Guard restored 'Unexpected file'
    } finally {[IO.File]::Delete($resource)}
}
try {
    New-Item "$common\kdcinfoc\sdkpath" -Force | Out-Null
    Set-ItemProperty "$common\kdcinfoc\sdkpath" path 'C:\Elsewhere\kdcsdk.dll'
    Test-Guard sdk 'kdcsdk.dll'
} finally {Remove-Item -LiteralPath "$common\kdcinfoc\sdkpath"}
Test-Guard traversal 'absolute local path' 'C:\Suite\..\Suite'
[byte[]]$data=[IO.File]::ReadAllBytes($png)
try {
    [IO.File]::Delete($png)
    Test-Guard missing 'Missing:'
    [byte[]]$other=$data.Clone()
    $other[-1]=$other[-1] -bxor 1
    [IO.File]::WriteAllBytes($png,$other)
    Test-Guard sameSize 'SHA256'
} finally {[IO.File]::WriteAllBytes($png,$data)}
try {
    New-Item $extra -ItemType File | Out-Null
    Test-Guard extra 'Unexpected file'
    if (!(Test-Path $extra)) {throw 'Unexpected removal'}
} finally {[IO.File]::Delete($extra)}
try {
    New-Item $pool -ItemType Directory -Force | Out-Null
    Test-Guard pool 'plugin directory'
    if (!(Test-Path $pool)) {throw 'Unexpected removal'}
} finally {[IO.Directory]::Delete($pool)}
try {
    New-Item $index | Out-Null
    Test-Guard index 'plgindex'
    if (!(Test-Path $index)) {throw 'Unexpected removal'}
} finally {Remove-Item -LiteralPath $index}
try {
    Set-ItemProperty $mgr forBiddenHost 'wps'
    Test-Guard hosts 'forBiddenHost'
    if ((Get-ItemPropertyValue $mgr forBiddenHost) -cne 'wps') {throw 'Unexpected overwrite'}
} finally {Set-ItemProperty $mgr forBiddenHost $settings}
try {
    New-ItemProperty $common disableGlobalInfoCollect -Value 1 -PropertyType DWord -Force | Out-Null
    Test-Guard type 'DWord'
    if ((Get-Item $common).GetValueKind('disableGlobalInfoCollect') -ne 'DWord') {throw 'Unexpected type change'}
} finally {New-ItemProperty $common disableGlobalInfoCollect -Value '1' -PropertyType String -Force | Out-Null}
try {
    Remove-ItemProperty $common modopsend
    Test-Guard deleted 'missing'
    if ('modopsend' -in (Get-Item $common).Property) {throw 'Unexpected recreation'}
} finally {Set-ItemProperty $common modopsend 'false'}
New-Item $cache -ItemType Directory -Force | Out-Null
Set-Content "$cache\3457107460.keys" 'sample'
Set-ItemProperty $common WindowCount '0'
$sync="$env:APPDATA\Kingsoft\office6\synccfg\default\head"
New-Item $sync -ItemType Directory -Force | Out-Null
Set-Content "$sync\workarea.cfg.lock" 'sample'
$backup="$env:APPDATA\Kingsoft\office6\backup"
New-Item $backup -ItemType Directory -Force | Out-Null
Set-Content "$backup\et_8216.bk" 'sample'
Set-Content "$backup\old.xls.F8A7E5080ED58445EEB04B2D2A16D20F.20261229214643923.et" 'sample'
Test-Guard preference
