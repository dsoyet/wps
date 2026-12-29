# Trusted external entry point. Never resolve tools or a baseline from Candidate.
param(
    [Parameter(Mandatory)][string]$Candidate,
    [ValidateSet('wps','et','wpp')][string]$Editor,
    [string]$Document,
    [switch]$LocalSettings
)
$ErrorActionPreference='Stop'
$report=[ordered]@{
    candidate=$Candidate; version='12.2.0.23196'; editor=$Editor
    manifest='4DA0A29A597192E44DF917B0B313BD7EB7CC5328202B57FCF783A9840BB20B0D'
    state='C6F779C30EB85DE79512DEB04BA0C9EF1FB2112C7662811F659EB129178E44CD'
    checked=0; result='refused'
}
function Assert-Local([string]$Path) {
    if ($Path -notmatch '^[A-Za-z]:\\[^:]+' -or $Path.Substring(2).Contains(':') -or
        $Path -cne [IO.Path]::GetFullPath($Path) -or $Path -match '[. ](\\|$)|[\\/]$' -or
        [IO.DriveInfo]::new($Path.Substring(0,3)).DriveType -ne 'Fixed') {throw "Expected absolute local path: $Path"}
    $current=$Path.Substring(0,3)
    foreach ($part in $Path.Substring(3).Split('\')) {
        $current=[IO.Path]::Combine($current,$part)
        if ([IO.File]::GetAttributes($current) -band [IO.FileAttributes]::ReparsePoint) {throw "Reparse point: $current"}
    }
}
function Assert-Hash($Path,$Expected) {
    $stream=[IO.File]::OpenRead($Path)
    try {$actual=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}
    finally {$stream.Dispose()}
    if ($actual -ne $Expected) {throw "$Path expected SHA256 $Expected, got $actual"}
}
function Test-Tree([IO.DirectoryInfo]$Dir) {
    foreach ($item in $Dir.EnumerateFileSystemInfos()) {
        $path=$item.FullName
        $key=$path.Substring($Candidate.Length+1)
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {throw "Reparse point: $path"}
        if ($item -is [IO.DirectoryInfo]) {
            if (!$folders.ContainsKey($key)) {throw "Unexpected folder: $path"}
            Test-Tree $item
        } else {
            $row=$expected[$key]
            if (!$row -or $row[0] -cne $key) {throw "Unexpected file: $path"}
            if ($item.Length -ne [long]$row[1]) {throw "$path expected $($row[1]) bytes, got $($item.Length)"}
            Assert-Hash $path $row[2]
            $expected.Remove($key)
            $report.checked++
        }
    }
}
$sha=[Security.Cryptography.SHA256]::Create()
try {
    if (![Environment]::Is64BitProcess) {throw 'Use 64-bit PowerShell'}
    Assert-Local $Candidate
    $file="$PSScriptRoot\23196.tsv"
    $state="$PSScriptRoot\pinned-state.ps1"
    Assert-Local $file
    Assert-Local $state
    Assert-Hash $file $report.manifest
    Assert-Hash $state $report.state
    $expected=@{}
    $folders=@{'office6\startup'=$true} # Empty Writer-created directory only
    foreach ($line in [IO.File]::ReadAllLines($file)) {
        $row=$line.Split([char]9)
        $expected.Add($row[0],$row)
        $dir=[IO.Path]::GetDirectoryName($row[0])
        while ($dir -and !$folders.ContainsKey($dir)) {
            $folders[$dir]=$true
            $dir=[IO.Path]::GetDirectoryName($dir)
        }
    }
    Test-Tree ([IO.DirectoryInfo]::new($Candidate))
    if ($expected.Count) {throw "Missing: $Candidate\$(@($expected.Keys)[0])"}
    $launch=@{WorkingDirectory="$Candidate\office6";FilePath="$Candidate\office6\$Editor.exe"}
    if ($Document) {
        Assert-Local $Document
        $target=switch -Regex ([IO.Path]::GetExtension($Document)) {
            '^\.docx?$' {'wps'} '^\.xlsx?$' {'et'} '^\.pptx?$' {'wpp'}
        }
        if (!$target -or $Editor -ne $target -or ![IO.File]::Exists($Document)) {throw "Unexpected document for $Editor : $Document"}
        $launch.ArgumentList='"'+$Document+'"'
    }
    $report.forceUpdateOnStart=& $state -Candidate $Candidate -LocalSettings:$LocalSettings
    if ($Editor) {Start-Process @launch}
    $report.result='verified'
    $report | ConvertTo-Json -Compress
} catch {
    $report.reason=$_.Exception.Message
    throw ($report | ConvertTo-Json -Compress)
} finally {$sha.Dispose()}
