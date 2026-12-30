param(
    [Parameter(Mandatory)][string]$Installer,
    [string]$Source,
    [switch]$WithoutLearningTips,
    [switch]$Pinned,
    [string]$Archive="$PSScriptRoot\..\dist\portable-candidate.zip",
    [switch]$PinnedV2
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root="$PSScriptRoot\.."
$lock=& "$PSScriptRoot\check.ps1" -Path $Installer | ConvertFrom-Json
$name='portable-candidate'
$fixed=$Pinned -or $PinnedV2
if ($fixed) {
    if ($Pinned -and $PinnedV2) {throw 'Select one pinned profile'}
    if ($WithoutLearningTips) {throw 'Pinned has its own fixed exclusions'}
    $name=if ($PinnedV2) {'portable-pinned-v2'} else {'portable-pinned'}
    if (!$PSBoundParameters.ContainsKey('Archive')) {$Archive="$root\dist\$name.zip"}
}
$profile=Get-Content "$root\profiles\$name.json" -Raw | ConvertFrom-Json
$csv=[IO.File]::ReadAllText("$root\$($profile.manifest)").Replace("`r`n","`n")
$stream=[IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($csv))
if ($lock.version -ne $profile.version -or (Get-FileHash -InputStream $stream).Hash -ne $profile.manifestSha256Lf) {
    throw 'Unexpected version or manifest'
}
$files=@{}
$manifest=[Text.StringBuilder]::new()
[long]$bytes=0
foreach ($row in ($csv | ConvertFrom-Csv)) {
    if ($row.platform -notin 'both',$profile.platform -or !$row.path.StartsWith($profile.prefix)) {continue}
    $relative=$row.path.Substring($profile.prefix.Length)
    if (!($profile.include | Where-Object {$relative.StartsWith($_)})) {continue}
    if ($fixed) {
        if ($profile.exclude | Where-Object {
            if ($_.EndsWith('\')) {$relative.StartsWith($_)} else {$relative -ceq $_}
        }) {continue}
        [void]$manifest.Append("$relative`t$($row.bytes)`t$($row.sha256)`n")
    }
    $files.Add($relative.Replace('\','/'),$row.sha256)
    $bytes+=[long]$row.bytes
}
if ($files.Count -ne $profile.files -or $bytes -ne $profile.bytes) {throw 'Unexpected closure'}
if ($WithoutLearningTips) {
    $tips=@($files.Keys | Where-Object { $_.StartsWith('office6/addons/klearningtips/') })
    if ($tips.Count -ne 4) {throw 'Unexpected learning tips manifest'}
    foreach ($entry in $tips) {$files.Remove($entry)}
}
$launcher="$PSScriptRoot\start-editor.ps1"
if (!$fixed) {$files.Add('start-editor.ps1',(Get-FileHash -LiteralPath $launcher).Hash)}
if ($PinnedV2) {
    # Only substitute the pinned manifest hash in the shared, unchanged M25 worker.
    $runtime=[Text.Encoding]::UTF8.GetBytes($manifest.ToString())
    $worker=[IO.File]::ReadAllText("$PSScriptRoot\verify-portable.ps1") -replace
        "(?m)^    manifest='[A-F0-9]{64}'$", "    manifest='$($profile.runtimeSha256)'"
    $workerBytes=[Text.Encoding]::UTF8.GetBytes($worker)
    if ((Get-FileHash -InputStream ([IO.MemoryStream]::new($runtime))).Hash -ne $profile.runtimeSha256 -or
        (Get-FileHash -InputStream ([IO.MemoryStream]::new($workerBytes))).Hash -ne $profile.workerSha256 -or
        (Get-FileHash -LiteralPath "$PSScriptRoot\start-pinned-v2.ps1").Hash -ne $profile.entrySha256 -or
        !$worker.Contains("state='$((Get-FileHash -LiteralPath "$PSScriptRoot\pinned-state.ps1").Hash)'")) {
        throw 'Unexpected v2 manifest or guard fingerprint'
    }
}
$target=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Archive)
if (!$target.EndsWith('.zip')) {throw 'Specify a ZIP archive'}
$building=!(Test-Path -LiteralPath $target)
$temp=$target
if ($building) {
    if (!$Source) {throw 'Provide -Source pointing to the M19 version directory in the build guest'}
    $dir=Get-Item -LiteralPath $Source
    if (!$dir.PSIsContainer -or $dir.Name -ne $lock.version) {throw 'Unexpected M19 directory'}
    $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    $temp="$target.$([guid]::NewGuid()).tmp"
}
try {
    if ($building) {
        $zip=[IO.Compression.ZipFile]::Open($temp,'Create')
        try {
            foreach ($name in ($files.Keys | Sort-Object)) {
                $file=if ($name -eq 'start-editor.ps1') {$launcher} else {Join-Path $dir.FullName $name}
                $null=[IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$file,$name,'Fastest')
            }
        } finally {$zip.Dispose()}
    }
    $zip=[IO.Compression.ZipFile]::OpenRead($temp)
    try {
        foreach ($entry in $zip.Entries) {
            $s=$entry.Open()
            try {$hash=(Get-FileHash -InputStream $s).Hash} finally {$s.Dispose()}
            if ($files[$entry.FullName] -ne $hash) {throw "Unexpected content: $($entry.FullName)"}
            $files.Remove($entry.FullName)
        }
        if ($files.Count) {throw 'Incomplete archive'}
    } finally {$zip.Dispose()}
    if ($building) {[IO.File]::Move($temp,$target)}
    if ($PinnedV2) {
        $guard="$root\dist\guard-v2"
        $null=[IO.Directory]::CreateDirectory($guard)
        [IO.File]::WriteAllBytes("$guard\23196.tsv",$runtime)
        [IO.File]::WriteAllBytes("$guard\verify-portable.ps1",$workerBytes)
        Copy-Item "$PSScriptRoot\start-pinned-v2.ps1" "$guard\start-pinned.ps1"
        Copy-Item "$PSScriptRoot\pinned-state.ps1" $guard
        Get-FileHash -LiteralPath "$guard\23196.tsv"
    } elseif ($Pinned) {
        $guard="$root\dist\guard"
        $null=[IO.Directory]::CreateDirectory($guard)
        [IO.File]::WriteAllText("$guard\23196.tsv",$manifest.ToString())
        Get-FileHash -LiteralPath "$guard\23196.tsv"
        Copy-Item "$PSScriptRoot\start-pinned.ps1","$PSScriptRoot\verify-portable.ps1","$PSScriptRoot\pinned-state.ps1" $guard
    }
    Get-FileHash -LiteralPath $target
} finally {
    if ($building -and [IO.File]::Exists($temp)) {[IO.File]::Delete($temp)}
}
