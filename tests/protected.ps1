# Non-destructive access tests against a dedicated deployment and harmless sibling fixtures.
param([ValidateSet('Guard','Guard30')][string]$GuardName='Guard')
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or $env:USERNAME -ne 'Reader' -or
    [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')) {
    throw 'Expected a disposable standard desktop'
}
$base="$env:ProgramFiles\WPSLab28"
$probe="$base\Probe"
if ([IO.File]::ReadAllText("$probe\test.txt") -cne 'original') {throw 'Expected clean probe'}
Add-Type @"
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class AccessTest {
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    static extern SafeFileHandle CreateFile(string path, uint rights, uint share,
        IntPtr security, uint disposition, uint flags, IntPtr template);
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    static extern bool MoveFile(string from, string to);
    public static int Rename(string from,string to) {
        return MoveFile(from,to) ? 0 : Marshal.GetLastWin32Error();
    }
    public static int Open(string path, uint rights) {
        using (var h=CreateFile(path,rights,7,IntPtr.Zero,3,0x2200000,IntPtr.Zero)) {
            return h.IsInvalid ? Marshal.GetLastWin32Error() : 0;
        }
    }
}
"@
$count=0
$targets=@($base,"$base\Suite","$base\Suite\office6","$base\Suite\office6\startup",
    "$base\Suite\office6\addons","$base\Suite\office6\wps.exe","$base\Suite\office6\kshell.dll",
    "$base\$GuardName","$base\$GuardName\23196.tsv","$base\$GuardName\verify-portable.ps1","$base\$GuardName\pinned-state.ps1",
    "$base\$GuardName\start-pinned.ps1",$probe,"$probe\test.txt")
foreach ($target in $targets) {
    if ([AccessTest]::Open($target,1)) {throw "Cannot read: $target"}
    $denied=@(2,4,16,256,65536,262144,524288)
    if ([IO.Directory]::Exists($target)) {$denied+=64}
    foreach ($access in $denied) {
        $status=[AccessTest]::Open($target,$access)
        if ($status -ne 5) {throw "Unexpected status $status opening $target for $access"}
        $count++
    }
}
foreach ($path in $env:ProgramFiles,"$env:SystemDrive\") {
    if ([AccessTest]::Open($path,64) -ne 5) {throw "Unprotected parent: $path"}
}
function Assert-Denied([scriptblock]$Test) {
    try {& $Test} catch [UnauthorizedAccessException] {return}
    throw "Unexpected write access: $Test"
}
Assert-Denied {[IO.File]::WriteAllText("$probe\new.txt",'test')}
Assert-Denied {[IO.Directory]::CreateDirectory("$probe\new")}
Assert-Denied {[IO.File]::WriteAllText("$probe\test.txt",'replacement')}
Assert-Denied {[IO.File]::Delete("$probe\test.txt")}
Assert-Denied {[IO.File]::Move("$probe\test.txt","$probe\moved.txt")}
if ([AccessTest]::Rename($probe,"$base\renamed") -ne 5) {throw 'Unexpected directory rename result'}
Assert-Denied {[IO.File]::Copy("$probe\other.txt","$probe\test.txt",$true)}
if ([IO.File]::ReadAllText("$probe\test.txt") -cne 'original') {throw 'Probe changed'}
[pscustomobject]@{readable=$targets.Count;denied=$count;parentDeleteDenied=2;probeDenied=7}|ConvertTo-Json -Compress
# After normal close, on the same disposable Reader account, verify rejection of a shadow tree.
$shadow="$env:LOCALAPPDATA\VirtualStore\Program Files\WPSLab28"
if (Test-Path -LiteralPath $shadow) {throw "Unexpected existing overlay: $shadow"}
$null=New-Item -ItemType Directory -Path $shadow -Force
try {
    $entry="$base\$GuardName\start-pinned.ps1"
    $argsList="-NoProfile -ExecutionPolicy RemoteSigned -File `"$entry`" -Candidate `"$base\Suite`" -Editor wps"
    $child=Start-Process "$PSHOME\powershell.exe" -ArgumentList $argsList -NoNewWindow -PassThru -Wait -RedirectStandardError C:\Run\negative.log
    if ($child.ExitCode -ne 1 -or (Get-Content C:\Run\negative.log -Raw) -notmatch 'unexpected VirtualStore') {
        throw 'Unexpected VirtualStore result'
    }
    "VirtualStore refused, exit $($child.ExitCode)"
} finally {[IO.Directory]::Delete($shadow)}
