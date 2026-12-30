# Optional deployment from a trusted build. Use elevated Windows PowerShell 5.1.
# The profile is a trust anchor. Do not obtain it from the candidate directory.
#Requires -RunAsAdministrator
param(
    [Parameter(Mandatory)][string]$Archive,
    [Parameter(Mandatory)][string]$Guard,
    [Parameter(Mandatory)][string]$Profile
)
$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or !(Test-Path -LiteralPath C:\Lab\lab.pub)) {throw 'Wrong lab guest'}
if (![Environment]::Is64BitProcess -or $PSVersionTable.PSEdition -ne 'Desktop') {
    throw 'Use 64-bit Windows PowerShell 5.1'
}
$parent=[Environment]::GetFolderPath('ProgramFiles')
$root="$parent\WPSLab28"
$drive=[IO.Path]::GetPathRoot($parent)
if ($parent -ne "${drive}Program Files" -or [IO.DriveInfo]::new($drive).DriveFormat -ne 'NTFS') {
    throw 'Expected the standard Program Files directory on NTFS'
}
# Require a trusted owner and exclude parent delete-child and ACL replacement.
$trusted=@('S-1-5-18','S-1-5-32-544','S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
foreach ($path in $drive,$parent) {
    if ([IO.File]::GetAttributes($path) -band [IO.FileAttributes]::ReparsePoint) {throw "Link: $path"}
    $acl=Get-Acl -LiteralPath $path
    if ($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -notin $trusted) {throw "Untrusted owner: $path"}
    $unsafe=if ($path -eq $drive) {0x500d0040} else {0x500d0156}
    foreach ($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
        if ($rule.AccessControlType -eq 'Allow' -and !($rule.PropagationFlags -band 2) -and
            $rule.IdentityReference.Value -notin $trusted -and ([int]$rule.FileSystemRights -band $unsafe)) {
            throw "Unexpected writable parent: $path"
        }
    }
}
if ([IO.Directory]::GetFileSystemEntries($parent,'WPSLab28').Count) {throw "Destination already exists: $root"}
$lock=Get-Content -LiteralPath $Profile -Raw | ConvertFrom-Json
if ($lock.name -cne 'portable-pinned-v2' -or $lock.version -ne '12.2.0.23196') {throw 'Unexpected profile'}
$Guard=(Get-Item -LiteralPath $Guard).FullName
$tools=@{}
function Read-Tool($Name,$Digest) {
    $path=Join-Path $Guard $Name
    if ([IO.File]::GetAttributes($path) -band [IO.FileAttributes]::ReparsePoint) {throw "Link: $path"}
    $bytes=[IO.File]::ReadAllBytes($path)
    if ($Digest -notmatch '^[0-9A-F]{64}$' -or (Get-FileHash -InputStream ([IO.MemoryStream]::new($bytes))).Hash -ne $Digest) {
        throw "Unexpected SHA256: $path"
    }
    $tools[$Name]=$bytes
    [Text.Encoding]::UTF8.GetString($bytes)
}
$entry=Read-Tool 'start-pinned.ps1' $lock.entrySha256
if (!$entry.Contains("expected='$($lock.workerSha256)'")) {throw 'Missing verifier pin'}
$worker=Read-Tool 'verify-portable.ps1' $lock.workerSha256
if ($worker -notmatch "(?m)^\s*state='([0-9A-F]{64})'") {throw 'Missing state pin'}
$null=Read-Tool 'pinned-state.ps1' $Matches[1]
if (!$worker.Contains("manifest='$($lock.runtimeSha256)'")) {throw 'Manifest pin mismatch'}
$manifest=Read-Tool '23196.tsv' $lock.runtimeSha256
$files=@{}
foreach ($line in $manifest.TrimEnd().Split([char]10)) {
    $name,$size,$hash=$line.Split([char]9)
    if ($name -match '(^|\\)\.{0,2}(\\|$)|[:/]' -or $hash -notmatch '^[0-9A-F]{64}$') {throw "Unsafe manifest line: $name"}
    $files.Add($name.Replace('\','/'),$hash)
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip=[IO.Compression.ZipFile]::OpenRead((Get-Item -LiteralPath $Archive).FullName)
try {
    $acl=[Security.AccessControl.DirectorySecurity]::new()
    $acl.SetSecurityDescriptorSddlForm('O:BAD:P(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)')
    $null=[IO.Directory]::CreateDirectory($root,$acl)
    # Resolve each target from the authenticated manifest, never from an unapproved entry.
    if ($zip.Entries.Count -ne $files.Count) {throw 'Unexpected archive size'}
    foreach ($name in $files.Keys) {
        $entry=$zip.GetEntry($name)
        if (!$entry) {throw "Missing archive member: $name"}
        $path=Join-Path "$root\Suite" $name
        $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$path)
        if ((Get-FileHash -LiteralPath $path).Hash -ne $files[$name]) {throw "Unexpected content: $name"}
    }
    $null=[IO.Directory]::CreateDirectory("$root\Suite\office6\startup")
    $null=[IO.Directory]::CreateDirectory("$root\Guard")
    foreach ($name in $tools.Keys) {[IO.File]::WriteAllBytes("$root\Guard\$name",$tools[$name])}
    $acl.SetSecurityDescriptorSddlForm('O:BAD:P(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)(A;OICI;0x1200a9;;;BU)')
    [IO.Directory]::SetAccessControl($root,$acl)
    [pscustomobject]@{root=$root;files=$files.Count;manifest=$lock.runtimeSha256;entry=$lock.entrySha256}
} finally {$zip.Dispose()}
