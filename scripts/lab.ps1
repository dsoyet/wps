param(
 [ValidateSet('boot','status','capture','key','run','put','get','stop','seal')][string]$Action,
 [ValidatePattern('^[a-z][a-z0-9-]+$')][string]$Name,
 [ValidatePattern('^[a-z][a-z0-9-]+$')][string]$Parent,
 [string]$Command,[string]$File,[switch]$Online,[switch]$Observe
)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
$d=(Resolve-Path "$PSScriptRoot\..\dist").Path
. "$d\settings.ps1"
$img="$Qemu\qemu-img.exe"
$state="$d\active.json"
$vm=if (Test-Path $state) {Get-Content $state -Raw | ConvertFrom-Json}
$proc=if ($vm) {Get-CimInstance Win32_Process -Filter "ProcessId=$($vm.pid)"}
$disk="$d\$Name.qcow2"
if ($Action -in 'boot','seal') {
    if ($Name -in "active","seed" -or $proc -or !$Name -or (Get-Item $d).LinkType) {throw 'Check active VM and path'}
    if ($Action -eq 'seal') {
        if ($Name -ne $vm.name -or !$vm.shutdown) {throw 'Normal shutdown required'}
        & $img info --backing-chain $disk
        (Get-Item $disk).IsReadOnly=$true
        return
    }
    if ((Get-Item $d).PSDrive.Free -lt 16GB) {throw 'Low free space'}
    if ($Observe -and (!$Online -or !$Parent -or (Test-Path "$d\$Name.pcap"))) {throw 'Capture requires a new online experiment'}
    if ($Parent) {
        $base=Get-Item "$d\$Parent.qcow2"
        if (!$base.IsReadOnly -or $base.LinkType -or (Test-Path $disk)) {throw 'Need immutable parent and new overlay'}
        & $img create -f qcow2 -F qcow2 -b $base.FullName $disk
    }
    if ((Get-Item $disk).LinkType) {throw "Linked disk"}
    $chain=& $img info --backing-chain --output=json $disk | ConvertFrom-Json
    foreach ($item in $chain) {
        $f=Get-Item $item.filename
        if ($f.LinkType -or $f.DirectoryName -ne $d -or $item.format -ne 'qcow2' -or $item.'virtual-size' -ne 64GB -or ($f.IsReadOnly -eq ($f.FullName -eq $disk))) {throw 'Unexpected chain'}
    }
    if ($chain.Count -lt 2 -or $chain[-1].filename -ne "$d\seed.qcow2") {throw 'Missing seed'}
    $restrict=if ($Online) {'off'} else {'on'}
    $params=@('-name',"wps-$Name",'-nodefaults','-machine','q35','-accel','whpx','-cpu','host','-smp','6,sockets=1,cores=6,threads=1','-m','8G','-vga','std','-display','none',
        '-drive',"if=pflash,format=raw,readonly=on,file=$Qemu\share\edk2-x86_64-code.fd",
        '-drive',"if=ide,format=qcow2,file=$disk",
        '-netdev',"user,id=lab,restrict=$restrict,ipv6=off,hostfwd=tcp:127.0.0.1:$Port-:22",'-device','e1000,netdev=lab',
        '-qmp',"tcp:127.0.0.1:$Monitor,server=on,wait=off")
    if ($Observe) {$params+=@('-object',"filter-dump,id=traffic,netdev=lab,file=$d\$Name.pcap")}
    $p=Start-Process "$Qemu\qemu-system-x86_64.exe" -ArgumentList ($params | ForEach-Object {'"'+$_+'"'}) -WindowStyle Hidden -RedirectStandardError "$d\$Name.err" -PassThru
    $record=@{pid=$p.Id; name=$Name; args=$params; chain=$chain.filename; shutdown=$false; start=[datetime]::UtcNow}
    $record | ConvertTo-Json | Set-Content $state
    Copy-Item $state "$d\$Name.json"
    return
}
if (!$proc -or $proc.Name -ne "qemu-system-x86_64.exe" -or !$proc.CommandLine.Contains("file=$d\$($vm.name).qcow2")) {throw 'Wrong or stopped VM'}
if ($Action -in 'capture','status','key') {
    $c=[Net.Sockets.TcpClient]::new('127.0.0.1',$Monitor)
    try {
        $c.ReceiveTimeout=10000
        $s=$c.GetStream()
        $r=[IO.StreamReader]::new($s)
        $w=[IO.StreamWriter]::new($s)
        $w.AutoFlush=$true
        if (!(($r.ReadLine() | ConvertFrom-Json).QMP)) {throw 'No QMP'}
        function Invoke-Qmp($op,$arguments=@{}) {
            $w.WriteLine((@{execute=$op;arguments=$arguments}|ConvertTo-Json -Depth 6 -Compress))
            do {$reply=$r.ReadLine() | ConvertFrom-Json} while ($reply.event)
            if (!$reply -or $reply.error) {throw "QMP failed $($reply.error.desc)"}
            $reply.return
        }
        $null=Invoke-Qmp qmp_capabilities
        if ((Invoke-Qmp query-name).name -ne "wps-$($vm.name)") {throw 'Wrong QMP endpoint'}
        if ($Action -eq 'capture') {Invoke-Qmp screendump @{filename="$d\screen.png";format='png'}}
        elseif ($Action -eq "key") { Invoke-Qmp send-key @{keys=@($Command.Split("-") | ForEach-Object {@{type="qcode";data=$_}})} }
        else {Invoke-Qmp query-status}
    } finally {$c.Dispose()}
    return
}
if ($Action -eq "get" -and ($File -notmatch "^[a-z0-9_-]+\.(csv|log|json|png|zip|pdf|txt|docx?|xlsx?|pptx?)$" -or $File -in "active.json","clean.json","seed.json","$($vm.name).json")) {throw "Unexpected output name"}
$options=@('-o',"UserKnownHostsFile=$d\known_hosts",'-o','StrictHostKeyChecking=accept-new','-o','BatchMode=yes','-o','IdentitiesOnly=yes','-o','ConnectTimeout=5','-i',"$d\lab")
$target="$account@127.0.0.1"
switch ($Action) {
 'put' {scp @options -P $Port $File "$($target):/Lab/"}
 'get' {scp @options -P $Port "$($target):/Lab/$File" "$d/"}
 'run' {
    $code='[Console]::OutputEncoding=[Text.Encoding]::UTF8; $ProgressPreference="SilentlyContinue"; $ErrorActionPreference="Stop"; if($env:COMPUTERNAME -ne "WPS-LAB"){throw "Wrong guest"}; Set-Location "$env:SystemDrive\Lab"; '+$Command
    ssh @options -p $Port $target powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -OutputFormat Text -EncodedCommand ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($code)))
 }
 'stop' {
    ssh @options -p $Port $target 'if /I "%COMPUTERNAME%"=="WPS-LAB" (shutdown /s /t 0) else (exit /b 1)'
    Wait-Process -Id $vm.pid -Timeout 120
    $vm.shutdown=$true
    $vm | ConvertTo-Json | Set-Content $state
    Copy-Item $state "$d\$($vm.name).json"
 }
}
