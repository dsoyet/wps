param(
 [Parameter(Mandatory)][ValidateSet('plan','apply','restore','verify')][string]$Action,
 [string]$Profile="$PSScriptRoot\..\profiles\minimal.json",
 [string]$Manifest="$PSScriptRoot\..\profiles\files.csv",
 [switch]$Inventory
)
$ErrorActionPreference='Stop'
if ($Inventory -and $Action -ne 'verify') {throw 'Use -Inventory with verify'}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$version='12.2.0.23196'
$baseline='B34F9B2D35E3FF6280335ECD51A0705D0AE06873B18D123A088BC5D16EC4884A'
$profileHash=(Get-FileHash -LiteralPath $Profile).Hash
$extension=$null
$baseFile=$Profile
$policy=$null
$localHash='10C15A82D6C555EFF79004B241330291CF334CFE3A64A78C681961BDAB7AB519'
$nativeHash='10CAB91B569F7DB003A634B1B07AA2CEB3FE5DA6E8C4ABD8CF7A2D36F8C376D9'
$parentDir=Split-Path -Parent (Resolve-Path -LiteralPath $Profile)
if ($profileHash -eq $nativeHash) {
    $policy=Get-Content -LiteralPath $baseFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $baseFile=Join-Path $parentDir $policy.extends
    if ((Get-FileHash -LiteralPath $baseFile).Hash -ne $localHash) {throw 'Unexpected local profile'}
}
if ($policy -or $profileHash -eq $localHash) {
    $extension=Get-Content -LiteralPath $baseFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $baseFile=Join-Path $parentDir $extension.extends
}
if ((Get-FileHash -LiteralPath $baseFile).Hash -ne '06B9C00EE4E67A8A2A1B67241D7DF7C58E1E71421447CB3AA5B35D31AC4D8AAF') {throw 'Unrecognized rules'}
$rules=Get-Content -LiteralPath $baseFile -Raw -Encoding UTF8 | ConvertFrom-Json
if ($extension) {$rules.groups+=$extension.groups}
if ($rules.baseline -ne $baseline -or $rules.version -ne $version -or (Get-FileHash -LiteralPath $Manifest).Hash -ne $baseline) {throw 'Unrecognized profile or manifest'}
$root=Join-Path $env:LOCALAPPDATA Kingsoft
$office=Join-Path $root 'WPS Office'
$key='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Kingsoft Office'
$id=Get-ItemProperty -LiteralPath $key
if ($id.DisplayVersion -ne $version -or $id.LocationRoot -ne "$office\$version" -or $id.UninstallString -ne "$office\$version\utility\uninst.exe") {throw 'Unsupported installation'}
$classes=@{doc='WPS';docx='WPS';xls='ET';xlsx='ET';ppt='WPP';pptx='WPP'}
foreach ($ext in $classes.Keys) {
    $editor=$classes[$ext]
    $progId=(Get-Item -LiteralPath "Registry::HKEY_CLASSES_ROOT\.$ext").GetValue('')
    if ($progId -ne "$editor.$ext.6") {throw "Unexpected association .$ext"}
    $open=(Get-Item -LiteralPath "Registry::HKEY_CLASSES_ROOT\$progId\shell\open\command").GetValue('')
    $expected='"{0}\{1}\office6\wps.exe" /prometheus /{2} "%1"' -f $office,$version,$editor
    if ($open -ne $expected) {throw "Unexpected open command .$ext"}
}
if ($extension) {
    # The official installer registers the x86 automation servers in this view.
    $com=@{wps='{000209FF-0000-4B30-A977-D214852036FF}';et='{45540001-5750-5300-4B49-4E47534F4655}';wpp='{44720441-94BF-4940-926D-4F38FECF2A48}'}
    $reg=[Microsoft.Win32.RegistryKey]::OpenBaseKey('ClassesRoot','Registry32')
    try {
        foreach ($editor in $com.Keys) {
            $clsid=$reg.OpenSubKey("K$editor.Application\CLSID").GetValue('')
            if ($clsid -ne $com[$editor]) {throw "Unexpected COM class for $editor"}
            $server=$reg.OpenSubKey("CLSID\$clsid\LocalServer32").GetValue('')
            $expected='"{0}\{1}\office6\wps.exe" /prometheus /{2} /Automation' -f $office,$version,$editor
            if ($server -ne $expected) {throw "Unexpected COM server for $editor"}
        }
    } finally {$reg.Dispose()}
}
$changes=0
$write=$Action -in 'apply','restore'
$box=Join-Path $env:LOCALAPPDATA "WPS-Lab-$version"
$vault="$box\original.zip"
$journal="$box\operations.jsonl"
function Assert-Plain($path) {
    if (([IO.File]::GetAttributes($path) -band [IO.FileAttributes]::ReparsePoint)) {throw "Reparse point: $path"}
}
function Test-Tree($dir) {
    Assert-Plain $dir
    foreach ($p in [IO.Directory]::EnumerateFileSystemEntries($dir)) {
        $attr=[IO.File]::GetAttributes($p)
        if ($attr -band [IO.FileAttributes]::ReparsePoint) {throw "Link: $p"}
        if ($attr -band [IO.FileAttributes]::Directory) {Test-Tree $p} else {$p}
    }
}
function Get-Digest($stream) {
    try {[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')} finally {$stream.Dispose()}
}
function Record($object,$operation) {
    $script:changes++
    [pscustomobject]@{utc=[datetime]::UtcNow.ToString('o');object=$object;action=$operation} | ConvertTo-Json -Compress | Add-Content -LiteralPath $journal -Encoding UTF8
}
$dir=[IO.DirectoryInfo]$env:LOCALAPPDATA
while ($dir) {Assert-Plain $dir.FullName; $dir=$dir.Parent}
Assert-Plain $root
# The offline baseline has neither a downloaded index nor a plugin pool.
if ($Action -ne 'restore') {
    $dir=[IO.DirectoryInfo]$env:APPDATA
    while ($dir) {Assert-Plain $dir.FullName; $dir=$dir.Parent}
    $addons=Join-Path $env:APPDATA 'Kingsoft\wps\addons'
    foreach ($p in 'Kingsoft','Kingsoft\wps','Kingsoft\wps\addons') {
        $path=Join-Path $env:APPDATA $p
        if (!(Test-Path -LiteralPath $path)) {break}
        Assert-Plain $path
        if (![IO.Directory]::Exists($path)) {throw 'Unexpected plugin path'}
    }
    foreach ($part in 'pool','list') {
        $path=Join-Path $addons $part
        if (!(Test-Path -LiteralPath $path)) {continue}
        Assert-Plain $path
        if ([IO.Directory]::GetFileSystemEntries($path).Length) {
            throw 'Unverified external WPS plugins. Restore remains available. Use a clean offline snapshot.'
        }
    }
    if (Test-Path 'HKCU:\Software\Kingsoft\Office\6.0\plugins\plgindex') {
        throw 'Unverified external WPS plugins. Online index present. Use a clean offline snapshot.'
    }
}
if (Test-Path -LiteralPath $box) {
    foreach ($entry in Test-Tree $box) {
        if ($entry -notin $journal,$vault,"$box\state.json") {throw "Unexpected quarantine entry: $entry"}
    }
}
$all=@{}
foreach ($file in Import-Csv -LiteralPath $Manifest -Encoding UTF8) {$all[$file.path]=$file}
$selected=@{}
foreach ($group in $rules.groups) {
    foreach ($file in $group.files) {
        $path=$file.path
        if (!$all.ContainsKey($path) -or $file.sha256 -ne $all[$path].sha256 -or $selected.ContainsKey($path)) {throw "Invalid rule $path"}
        $selected[$path]=$file
    }
}
$sha=[Security.Cryptography.SHA256]::Create()
$allPresent=@{}
foreach ($p in Test-Tree $office) {
    $rel=$p.Substring($root.Length+1)
    if (!$all.ContainsKey($rel)) {throw "Unknown file: $rel"}
    if ((Get-Digest ([IO.File]::OpenRead($p))) -ne $all[$rel].sha256) {throw "Unexpected contents: $rel"}
    $allPresent[$rel]=$true
}
foreach ($rel in $all.Keys) {
    if (!$allPresent[$rel] -and !$selected[$rel]) {throw "Missing required file: $rel"}
}
$tasks=@()
if ($rules.tasks.Count) {
    $scheduler=New-Object -ComObject Schedule.Service
    $scheduler.Connect()
    $folder=$scheduler.GetFolder('\')
    $u=[regex]::Escape($env:USERNAME)
    $patterns=@("^WpsExternal_$($u)_\d{14}$","^WpsExternal_$($u)_startup$","^WpsUpdateTask_$u$","^WpsWakeWnsLogonTask$")
    $found=@{}
    foreach ($t in $folder.GetTasks(1)) {
        $index=-1
        for ($i=0;$i -lt $patterns.Count;$i++) {
            if ($t.Name -match $patterns[$i]) {$index=$i}
        }
        if ($index -lt 0) {continue}
        if ($found[$index]) {throw 'Ambiguous task set'}
        $found[$index]=$true
        $acts=$t.Definition.Actions
        if ($acts.Count -ne 1 -or $acts.Item(1).Type -ne 0) {throw 'Unexpected task action'}
        $a=$acts.Item(1)
        $matchesRule=@($rules.tasks[$index] | Where-Object { "$root\$($_.exe)" -eq [IO.Path]::GetFullPath($a.Path.Trim('"')) -and $_.args -ceq $a.Arguments })
        if ($matchesRule.Count -ne 1) {throw "Unexpected task: $($t.Name)"}
        $tasks+=$t
    }
    if ($tasks.Count -ne $rules.tasks.Count) {throw 'Unexpected task set'}
}
$backed=Test-Path -LiteralPath $vault
function Test-PluginPolicy {
    if (!(Test-Path -LiteralPath (Split-Path $policy.key))) {throw 'Missing plugin settings'}
    if (!(Test-Path -LiteralPath $policy.key)) {return $false}
    $key=Get-Item -LiteralPath $policy.key
    if ($key.SubKeyCount -or $key.ValueCount -ne 1 -or
        $key.GetValueNames()[0] -cne $policy.name -or $key.GetValueKind($policy.name) -ne 'String' -or
        $key.GetValue($policy.name) -cne $policy.value) {throw 'Unexpected plugin manager settings'}
    return $true
}
if ($policy -and (Test-PluginPolicy) -and !$backed) {throw 'Existing plugin manager settings'}
$missing=@($selected.Keys | Where-Object {!$allPresent[$_]})
if (!$backed -and ($missing.Count -or @($tasks | Where-Object {!$_.Enabled}).Count)) {throw 'Original state or recovery archive required'}
if ($write) {
    $running=Get-Process | Where-Object {$_.Path -like "$office\*"}
    if ($running) {throw "Close WPS normally first: $($running.Name)"}
}
if ($Action -eq 'plan') {
    [pscustomobject]@{mode='dry-run';version=$version;groups=$rules.groups;tasks=@($tasks | Select-Object Name,Enabled);taskRules=$rules.tasks;missing=$missing;policy=$policy} | ConvertTo-Json -Depth 8
    return
}
if (!$backed -and $Action -eq 'apply') {
    if (Test-Path -LiteralPath $box) {throw 'Inspect incomplete backup before retry'}
    [IO.Directory]::CreateDirectory($box) | Out-Null
    $zip=[IO.Compression.ZipFile]::Open("$vault.tmp",'Create')
    try {
        $meta=foreach ($rel in $selected.Keys) {
            $f=Get-Item -LiteralPath "$root\$rel" -Force
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$f.FullName,$rel)
            [pscustomobject]@{path=$rel;attributes=[int]$f.Attributes;creation=$f.CreationTimeUtc.Ticks;modified=$f.LastWriteTimeUtc.Ticks}
        }
        @{files=@($meta);tasks=@($tasks | Select-Object -ExpandProperty Name);profile=$profileHash} | ConvertTo-Json -Depth 5 | Set-Content "$box\state.json" -Encoding UTF8
    } finally {$zip.Dispose()}
    [IO.File]::Move("$vault.tmp",$vault)
    $backed=$true
}
if ($backed) {
    $state=Get-Content "$box\state.json" -Raw | ConvertFrom-Json
    if ($state.profile -ne $profileHash -or $state.files.Count -ne $selected.Count -or
        (Compare-Object @($selected.Keys) @($state.files.path))) {throw 'Wrong quarantine state'}
    $zip=[IO.Compression.ZipFile]::OpenRead($vault)
    try {
        foreach ($rel in $selected.Keys) {
            if ((Get-Digest ($zip.GetEntry($rel).Open())) -ne $selected[$rel].sha256) {throw "Bad backup: $rel"}
        }
        foreach ($task in $tasks) {if ($task.Name -notin $state.tasks) {throw 'Task identity changed'}}
        if ($write) {
            $restore=$Action -eq 'restore'
            foreach ($f in $state.files) {
                $rel=$f.path
                if (!$selected.ContainsKey($rel)) {throw 'Unexpected recovery entry'}
                $target="$root\$rel"
                $parent=[IO.DirectoryInfo][IO.Path]::GetDirectoryName($target)
                while ($parent) {Assert-Plain $parent.FullName; $parent=$parent.Parent}
                if ($restore -and !$allPresent[$rel]) {
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($zip.GetEntry($rel),$target,$false)
                    [IO.File]::SetCreationTimeUtc($target,[datetime]::new([long]$f.creation,[DateTimeKind]::Utc))
                    [IO.File]::SetLastWriteTimeUtc($target,[datetime]::new([long]$f.modified,[DateTimeKind]::Utc))
                    [IO.File]::SetAttributes($target,[IO.FileAttributes]$f.attributes)
                    Record $rel restore
                } elseif (!$restore -and $allPresent[$rel]) {
                    Assert-Plain $target
                    if ((Get-Digest ([IO.File]::OpenRead($target))) -ne $selected[$rel].sha256) {throw "Changed before removal: $rel"}
                    [IO.File]::Delete($target)
                    Record $rel quarantine
                }
            }
            foreach ($task in $tasks) {
                if ($task.Enabled -ne $restore) {
                    $task.Enabled=$restore
                    Record $task.Name "Enabled=$restore"
                }
            }
            if ($policy -and (Test-PluginPolicy) -eq $restore) {
                if ($restore) {
                    [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKey($policy.key.Substring(6))
                    Record $policy.key restore
                } else {
                    New-Item -Path $policy.key | Out-Null
                    New-ItemProperty -LiteralPath $policy.key -Name $policy.name -Value $policy.value -PropertyType String | Out-Null
                    Record $policy.key configure
                }
            }
        }
    } finally {$zip.Dispose()}
}
$count=0
foreach ($rel in $selected.Keys) {
    if ([IO.File]::Exists("$root\$rel")) {
        if ((Get-Digest ([IO.File]::OpenRead("$root\$rel"))) -ne $selected[$rel].sha256) {throw 'Verification failed'}
        $count++
    }
}
$enabled=@($tasks | Where-Object {$folder.GetTask($_.Name).Enabled}).Count
$status=if ($count -eq $selected.Count -and $enabled -eq $tasks.Count) {
    if ($backed) {'restored'} else {'original'}
} elseif (!$count -and !$enabled) {'trimmed'} else {'partial'}
$result=[ordered]@{mode=$Action;state=$status;changes=$changes;removed=$selected.Count-$count;tasksDisabled=$tasks.Count-$enabled}
if ($policy) {
    $result.policyApplied=Test-PluginPolicy
    $result.policyHash=$nativeHash
    if ($result.policyApplied -ne ($status -eq 'trimmed')) {$status=$result.state='partial'}
}
if ($Inventory -and $status -ne 'partial') {
    $result.version=$version
    $result.profile=$profileHash
    $result.files=@($allPresent.Keys | Sort-Object | ForEach-Object {$all[$_]})
}
$result | ConvertTo-Json -Depth 4 -Compress
if ($status -eq 'partial' -or ($Action -eq 'apply' -and $status -ne 'trimmed') -or ($Action -eq 'restore' -and $status -eq 'trimmed')) {throw 'Incomplete operation'}

