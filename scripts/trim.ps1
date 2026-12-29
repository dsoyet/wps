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
$deep=$null
$deepHash='61D247FEAD46CDB6369B76CB42F0E9FC1640D3221E01052DEE36CB2AB0B4DA34'
$compact=$null
$compactHash='1AD2B3DCEF5E4F0A1513716E4E397D8B6BF25E45F16DE9D5398FBAF58BB6D978'
$minimalLocal=$null
$minimalHash='93A6B1E0594E5EF1020F6AC775AED041AF8D67B842F235132C51E7D6B061B994'
$increments=@()
if ($profileHash -eq 'E9D92237C33B6A4962414576A75732E2B9F12BFA0D8CD68B1E44626C34BD8062') {
    $v2=Get-Content -LiteralPath $Profile -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($component in $v2.components) {
        $file=Join-Path $parentDir $component.file
        if ((Get-FileHash -LiteralPath $file).Hash -ne $component.sha256) {throw "Unexpected component: $file"}
        $increments+=Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
    }
    $baseFile=Join-Path $parentDir $v2.extends
    if ((Get-FileHash -LiteralPath $baseFile).Hash -ne $minimalHash) {throw 'Unexpected minimal-local profile'}
}
if ($increments.Count -or $profileHash -eq $minimalHash) {
    $minimalLocal=Get-Content -LiteralPath $baseFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $baseFile=Join-Path $parentDir $minimalLocal.extends
    if ((Get-FileHash -LiteralPath $baseFile).Hash -ne $compactHash) {throw 'Unexpected compact profile'}
    foreach ($name in 'home','apps') {
        $file=Join-Path $parentDir "$name.json"
        if ((Get-FileHash -LiteralPath $file).Hash -ne $minimalLocal.components.$name) {throw "Unexpected $name rules"}
    }
    $homeRules=Get-Content -LiteralPath "$parentDir\home.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    $appRules=Get-Content -LiteralPath "$parentDir\apps.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    . "$PSScriptRoot\home.ps1"
    . "$PSScriptRoot\apps.ps1"
}
if ($minimalLocal -or $profileHash -eq $compactHash) {
    $compact=Get-Content -LiteralPath $baseFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $baseFile=Join-Path $parentDir $compact.extends
    if ((Get-FileHash -LiteralPath $baseFile).Hash -ne $deepHash) {throw 'Unexpected deep profile'}
    $officeKey='HKCU:\Software\Kingsoft\Office'
    $common="$officeKey\6.0\Common"
    if ($Action -ne 'restore') {
        if ((Get-ItemPropertyValue $officeKey languages) -cne 'en_US' -or
            (Get-ItemPropertyValue $common DefaultLanguage) -ne 0x409 -or
            (Get-ItemPropertyValue "$common\Local" UILanguage) -ne 0x409) {throw 'Expected en_US installation and UI'}
    }
}
if ($compact -or $profileHash -eq $deepHash) {
    $deep=Get-Content -LiteralPath $baseFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $baseFile=Join-Path $parentDir $deep.extends
    if ((Get-FileHash -LiteralPath $baseFile).Hash -ne $nativeHash) {throw 'Unexpected native profile'}
}
if ($deep) {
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
if ($deep) {$rules.groups+=$deep.groups}
if ($compact) {
    foreach ($group in $rules.groups) {
        if ($group.id -in 'cefgb','vulkan') {$group.dependencies='See cef-vga for the compact graphics requirements'}
    }
    $rules.groups+=$compact.groups
}
if ($minimalLocal) {
    foreach ($group in $rules.groups) {
        if ($group.id -in 'cefgb','vulkan','cef-vga') {$group.dependencies='Superseded by full browser removal'}
        if ($group.id -eq 'dictionaries') {$group.dependencies='English spelling retained'}
    }
    $rules.groups+=$homeRules.groups+$appRules.groups+$minimalLocal.groups
    foreach ($part in $increments) {$rules.groups+=$part.groups}
}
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
$allowed=@($journal,$vault,"$box\state.json")
if ($minimalLocal) {$allowed+=@("$box\home.zip","$box\apps.zip")}
if (Test-Path -LiteralPath $box) {
    foreach ($entry in Test-Tree $box) {
        if ($entry -notin $allowed) {throw "Unexpected quarantine entry: $entry"}
    }
}
$all=@{}
foreach ($file in Import-Csv -LiteralPath $Manifest -Encoding UTF8) {$all[$file.path]=$file}
if ($increments.Count) {
    # Same signed installer, localized display label in setup.cfg. This file
    # stays in the tree and is verified on every action, never transformed.
    $os=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    if ($os.CurrentBuild -eq '26300' -and $os.UBR -eq 9457 -and $os.EditionID -eq 'Enterprise' -and
        (Get-WinSystemLocale).Name -eq 'en-US') {
        $setup=$all["WPS Office\$version\office6\cfgs\setup.cfg"]
        $setup.sha256='E9B005AC8661283D55083E38B97508937F74C9F7CA4FBCA05F14396D05EAC8FE'
        $setup.bytes='783'
        # These additional HKCU registrations were present on both Win11 installs.
        foreach ($photo in $appRules.photos) {
            if ($photo.ext -in 'emf','ico','wdp') {$photo.associated=$true}
        }
    } elseif ($os.EditionID -ne 'ServerStandard' -or $os.CurrentBuild -ne '26100' -or $os.UBR -ne 32995 -or
              (Get-WinSystemLocale).Name -ne 'zh-CN') {throw 'Unverified operating system for minimal-local-v2'}
}
$selected=@{}
foreach ($group in $rules.groups) {
    foreach ($file in $group.files) {
        $path=$file.path
        if (!$all.ContainsKey($path) -or $file.sha256 -ne $all[$path].sha256 -or $selected.ContainsKey($path)) {throw "Invalid rule $path"}
        $selected[$path]=$file
    }
}
$sha=[Security.Cryptography.SHA256]::Create()
$tabs=@{}
$edited=@{}
# Compact extends the Writer ribbon transformation on the same original.
foreach ($tab in $deep.tabs) {$tabs[$tab.path]=$tab}
foreach ($tab in $compact.tabs) {$tabs[$tab.path]=$tab}
if ($minimalLocal) {
    foreach ($tab in $homeRules.tabs) {$tabs[$tab.path]=$tab}
    foreach ($tab in $appRules.tabs) {$tabs[$tab.path]=$tab}
    $localTabs=@($minimalLocal.tabs)
    foreach ($part in $increments) {$localTabs+=$part.tabs}
    foreach ($tab in $localTabs) {
        # Apply the local edits after any inherited edits, validating one final digest.
        if ($tabs[$tab.path].edits) {$tab.edits=@($tabs[$tab.path].edits)+$tab.edits}
        $tabs[$tab.path]=$tab
    }
    foreach ($rel in $selected.Keys) {$tabs.Remove($rel)}
}
$backupPaths=@($selected.Keys)+@($tabs.Keys)
$allPresent=@{}
foreach ($p in Test-Tree $office) {
    $rel=$p.Substring($root.Length+1)
    if (!$all.ContainsKey($rel)) {throw "Unknown file: $rel"}
    $digest=Get-Digest ([IO.File]::OpenRead($p))
    if ($digest -ne $all[$rel].sha256) {
        if (!$tabs[$rel] -or $digest -ne $tabs[$rel].sha256) {throw "Unexpected contents: $rel"}
        $edited[$rel]=$true
    }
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
if ($edited.Count -and !$backed) {throw 'Unexpected ribbon settings'}
$caches=@()
if ($deep) {
    $cache="$env:APPDATA\Kingsoft\office6\cache"
    $dir=[IO.DirectoryInfo]$cache
    while ($dir) {
        if (Test-Path -LiteralPath $dir.FullName) {Assert-Plain $dir.FullName}
        $dir=$dir.Parent
    }
    foreach ($app in 'wps','et','wpp','pdf','wpsoffice') {
        $path="$cache\12_2_0_23196bin$($app)cache.merge"
        if (Test-Path -LiteralPath $path) {
            Assert-Plain $path
            if (!$edited.Count -and $Action -in 'plan','apply') {throw 'Use a fresh installation before editor startup'}
            $caches+=$path
        }
    }
}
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
function Test-StartupSetting {
    $key=Get-Item -LiteralPath $common
    $name=$v2.startup.name
    if ($name -notin $key.GetValueNames()) {return $false}
    if ($key.GetValueKind($name) -ne 'String' -or $key.GetValue($name) -cne $v2.startup.after) {
        throw 'Unexpected startup collection setting'
    }
    return $true
}
function Get-CollectionValue {
    $key=Get-Item -LiteralPath $common
    $name=$minimalLocal.collection.name
    $value=$key.GetValue($name)
    if ($value -notin '0','1' -or $key.GetValueKind($name) -ne 'String') {throw 'Unexpected data collection setting'}
    return $value
}
function Set-CollectionValue([string]$value) {
    if ((Get-CollectionValue) -ne $value) {
        $name=$minimalLocal.collection.name
        Set-ItemProperty -LiteralPath $common -Name $name -Value $value
        Record "$common\$name" "REG_SZ=$value"
    }
}
if ($minimalLocal) {
    $appState=Invoke-AppRules inspect
    $homeState=Invoke-HomeRules inspect
    if ($increments.Count -and (Test-StartupSetting) -and !$backed) {throw 'Expected absent modopsend before apply'}
    $collection=Get-CollectionValue
    if (!$backed -and ($appState -ne 'original' -or $homeState -ne 'original' -or $collection -ne $minimalLocal.collection.before)) {
        throw 'Expected original local entry points and settings'
    }
}
if ($Action -eq 'plan') {
    $plan=[ordered]@{mode='dry-run';version=$version;groups=$rules.groups;tasks=@($tasks | Select-Object Name,Enabled);taskRules=$rules.tasks;missing=$missing;policy=$policy;tabs=@($tabs.Values | Sort-Object path)}
    if ($minimalLocal) {
        $plan.collection=$minimalLocal.collection
        $plan.components=$minimalLocal.components
        if ($increments.Count) {$plan.startup=$v2.startup}
        $plan.home=$homeState
        $plan.apps=$appState
    }
    $plan | ConvertTo-Json -Depth 8
    return
}
if (!$backed -and $Action -eq 'apply') {
    if (Test-Path -LiteralPath $box) {throw 'Inspect incomplete backup before retry'}
    [IO.Directory]::CreateDirectory($box) | Out-Null
    $zip=[IO.Compression.ZipFile]::Open("$vault.tmp",'Create')
    try {
        $meta=foreach ($rel in $backupPaths) {
            $f=Get-Item -LiteralPath "$root\$rel" -Force
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$f.FullName,$rel)
            [pscustomobject]@{path=$rel;attributes=[int]$f.Attributes;creation=$f.CreationTimeUtc.Ticks;modified=$f.LastWriteTimeUtc.Ticks}
        }
        $savedState=@{files=@($meta);tasks=@($tasks | Select-Object -ExpandProperty Name);profile=$profileHash}
    } finally {$zip.Dispose()}
    if ($minimalLocal) {
        Invoke-HomeRules backup
        Invoke-AppRules backup
        $savedState.home=(Get-FileHash -LiteralPath "$box\home.zip").Hash
        $savedState.apps=(Get-FileHash -LiteralPath "$box\apps.zip").Hash
        $savedState.collection=$collection
    }
    $savedState | ConvertTo-Json -Depth 5 | Set-Content "$box\state.json" -Encoding UTF8
    [IO.File]::Move("$vault.tmp",$vault)
    $backed=$true
}
if ($backed) {
    $state=Get-Content "$box\state.json" -Raw | ConvertFrom-Json
    if ($state.profile -ne $profileHash -or $state.files.Count -ne $backupPaths.Count -or
        (Compare-Object $backupPaths @($state.files.path))) {throw 'Wrong quarantine state'}
    if ($minimalLocal -and ($state.collection -cne $minimalLocal.collection.before -or
        $state.home -ne (Get-FileHash -LiteralPath "$box\home.zip").Hash -or
        $state.apps -ne (Get-FileHash -LiteralPath "$box\apps.zip").Hash)) {throw 'Unexpected local settings backup'}
    $zip=[IO.Compression.ZipFile]::OpenRead($vault)
    try {
        foreach ($rel in $backupPaths) {
            if ((Get-Digest ($zip.GetEntry($rel).Open())) -ne $all[$rel].sha256) {throw "Bad backup: $rel"}
        }
        foreach ($task in $tasks) {if ($task.Name -notin $state.tasks) {throw 'Task identity changed'}}
        if ($write) {
            $restore=$Action -eq 'restore'
            if ($minimalLocal -and !$restore) {
                Invoke-HomeRules apply
                Invoke-AppRules apply
                Set-CollectionValue $minimalLocal.collection.after
                if ($increments.Count -and !(Test-StartupSetting)) {
                    New-ItemProperty -LiteralPath $common -Name $v2.startup.name -PropertyType String -Value $v2.startup.after | Out-Null
                    Record "$common\modopsend" configure
                }
            }
            if ($restore -and $edited.Count) {
                foreach ($path in $caches) {
                    $saved="$path.$([guid]::NewGuid()).bak"
                    [IO.File]::Move($path,$saved)
                    [pscustomobject]@{operation="preserve-cache";file=$saved} | ConvertTo-Json -Compress | Add-Content -LiteralPath $journal -Encoding UTF8
                }
            }
            foreach ($f in $state.files) {
                $rel=$f.path
                $target="$root\$rel"
                $parent=[IO.DirectoryInfo][IO.Path]::GetDirectoryName($target)
                while ($parent) {Assert-Plain $parent.FullName; $parent=$parent.Parent}
                if ($tabs.ContainsKey($rel)) {
                    if ($edited.ContainsKey($rel) -ne $restore) {continue}
                    Assert-Plain $target
                    $original=$all[$rel].sha256
                    $modified=$tabs[$rel].sha256
                    $expected=if ($restore) {$modified} else {$original}
                    if ((Get-Digest ([IO.File]::OpenRead($target))) -ne $expected) {throw 'Ribbon changed'}
                    $tmp="$target.$([guid]::NewGuid()).tmp"
                    [IO.Compression.ZipFileExtensions]::ExtractToFile($zip.GetEntry($rel),$tmp,$false)
                    if (!$restore) {
                        # A single-byte mapping preserves all bytes outside the selected commands.
                        $pattern='(?m)^[ \t]*<(?:KAlwaysShowSeparatorCommand idKey="(?:PDFWpsCopilotEntry|WpsCopilotAI)"|KRbTabProxyCommand [^\r\n]+id="CT_Copilot"[^\r\n]+?)/>\r?\n'
                        $encoding=[Text.Encoding]::GetEncoding(28591)
                        $content=$encoding.GetString([IO.File]::ReadAllBytes($tmp))
                        if ($rel -in $deep.tabs.path) {$content=$content -creplace $pattern,''}
                        foreach ($edit in $tabs[$rel].edits) {
                            if (!$content.Contains($edit.before)) {throw "Missing command in $rel"}
                            $content=$content.Replace($edit.before,[string]$edit.after)
                        }
                        [IO.File]::WriteAllText($tmp,$content,$encoding)
                        if ((Get-Digest ([IO.File]::OpenRead($tmp))) -ne $modified) {throw 'Ribbon transform mismatch'}
                    }
                    [IO.File]::Replace($tmp,$target,"$tmp.bak")
                    [IO.File]::Delete("$tmp.bak")
                    [IO.File]::SetLastWriteTimeUtc($target,[datetime]::new([long]$f.modified,[DateTimeKind]::Utc))
                    Record $rel $Action
                    continue
                }
                if (!$selected.ContainsKey($rel)) {throw 'Unexpected recovery entry'}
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
            if ($minimalLocal -and $restore) {
                Invoke-AppRules restore
                Invoke-HomeRules restore
                Set-CollectionValue $minimalLocal.collection.before
                if ($increments.Count -and (Test-StartupSetting)) {
                    Remove-ItemProperty -LiteralPath $common -Name $v2.startup.name
                    Record "$common\modopsend" restore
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
    foreach ($rel in $tabs.Keys) {
        $digest=Get-Digest ([IO.File]::OpenRead("$root\$rel"))
        if ($digest -eq $tabs[$rel].sha256) {
            $all[$rel].sha256=$digest
            $all[$rel].bytes=[string]$tabs[$rel].bytes
            if ($status -ne 'trimmed') {$status='partial'}
        } elseif ($digest -ne $all[$rel].sha256 -or $status -eq 'trimmed') {$status='partial'}
    }
    $result.state=$status
    $result.policyApplied=Test-PluginPolicy
    $result.policyHash=$nativeHash
    if ($result.policyApplied -ne ($status -eq 'trimmed')) {$status=$result.state='partial'}
}
if ($minimalLocal) {
    if ($increments.Count) {
        $result.startupCollectionDisabled=Test-StartupSetting
        if ($result.startupCollectionDisabled -ne ($status -eq 'trimmed')) {$status=$result.state='partial'}
    }
    $result.home=Invoke-HomeRules inspect
    $result.apps=Invoke-AppRules inspect
    $result.disableGlobalInfoCollect=Get-CollectionValue
    $expected=if ($status -eq 'trimmed') {'trimmed'} else {'original'}
    $setting=if ($status -eq 'trimmed') {$minimalLocal.collection.after} else {$minimalLocal.collection.before}
    if ($result.home -ne $expected -or $result.apps -ne $expected -or $result.disableGlobalInfoCollect -ne $setting) {
        $status=$result.state='partial'
    }
}
if ($Inventory -and $status -ne 'partial') {
    $result.version=$version
    $result.profile=$profileHash
    $result.files=@($allPresent.Keys | Sort-Object | ForEach-Object {$all[$_]})
}
$result | ConvertTo-Json -Depth 4 -Compress
if ($status -eq 'partial' -or ($Action -eq 'apply' -and $status -ne 'trimmed') -or ($Action -eq 'restore' -and $status -eq 'trimmed')) {throw 'Incomplete operation'}

