param([Parameter(Mandatory)][ValidatePattern('^[a-z0-9-]+$')][string]$Tag)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path "$PSScriptRoot\lab.pub")) {throw 'Wrong guest'}
Add-Type @"
using System.Runtime.InteropServices;
public class Space {
 [DllImport("kernel32",SetLastError=true)]
 public static extern bool GetFileInformationByHandleEx(Microsoft.Win32.SafeHandles.SafeFileHandle file,int info,byte[] result,int size);
}
"@
function Get-Files($dir) {
    foreach ($file in Get-ChildItem -LiteralPath $dir -Force) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) {throw "Unexpected link $file"}
        if ($file.PSIsContainer) {Get-Files $file.FullName} else {$file}
    }
}
$roots=[ordered]@{local=$env:LOCALAPPDATA;roaming=$env:APPDATA;machine=$env:ProgramData;programs=${env:ProgramFiles(x86)}}
$sha=[Security.Cryptography.SHA256]::Create()
foreach ($scope in $roots.Keys) {
    $dir=Join-Path $roots[$scope] Kingsoft
    if (!(Test-Path $dir)) {continue}
    if ((Get-Item $dir).Attributes -band [IO.FileAttributes]::ReparsePoint) {throw 'Linked root'}
    Get-Files $dir | ForEach-Object {
        $name=$_.FullName
        $stream=[IO.File]::OpenRead($name)
        try {
            $info=New-Object byte[] 24
            if (![Space]::GetFileInformationByHandleEx($stream.SafeFileHandle,1,$info,24)) {throw "Size error $name"}
            $allocated=[BitConverter]::ToInt64($info,0)
            $reader=[IO.BinaryReader]::new($stream)
            $machine=0
            if ($stream.Length -ge 64 -and $reader.ReadUInt16() -eq 23117) {
                $stream.Position=60
                $offset=$reader.ReadUInt32()
                if ($offset+6 -le $stream.Length) {
                    $stream.Position=$offset
                    if ($reader.ReadUInt32() -eq 17744) {$machine=$reader.ReadUInt16()}
                }
            }
            $stream.Position=0
            $hash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')
        } finally {$stream.Dispose()}
        $version=if ($machine) {[Diagnostics.FileVersionInfo]::GetVersionInfo($name).FileVersion}
        [pscustomobject]@{path=$name.Substring($dir.Length+1);bytes=$_.Length;allocated=$allocated;sha256=$hash;type=$_.Extension;machine=$machine;version=$version}
    } | Export-Csv "$PSScriptRoot\$Tag-$scope.csv" -NoTypeInformation -Encoding UTF8
}
