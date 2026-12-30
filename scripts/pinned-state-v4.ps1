# Run from the trusted verifier, after validating every file in Candidate.
param([Parameter(Mandatory)][string]$Candidate,[switch]$LocalSettings)
$ErrorActionPreference='Stop'
$office='Software\Kingsoft\Office\6.0'
$skin="$office\plugins\kskincenter"
$last="$skin\users\default\wpsoffice"
$sdk="$office\Common\kdcinfoc\sdkpath"
$sdkFile="$Candidate\office6\addons\kdcsdk\kdcsdk.dll"
$previous=$null
if ($LocalSettings -and $Candidate.EndsWith('\apps\wps\12.2.0.23196-pinned.5\Suite')) {
    $previous=$sdkFile.Replace('\wps\12.2.0.23196-pinned.5\Suite\', '\wps\12.2.0.23196-pinned.4\Suite\')
}
$migrate=$false
$updateStatus='absent'
$required=@{
    "$office\Common"=@{modopsend='false';disableGlobalInfoCollect='1'}
    "$office\plugins\kpluginmgr"=@{forBiddenHost='ksomisc;wps;et;wpp;wpsoffice;wpscenter;pdf;wpspdf'}
}
$vendor='(?i)kingsoft|wps(?:external|update|wake|cloudsvr|office|center|repair)|(?:^|[\\\s"])((k?wp[sp]|et|ksomisc|ksolaunch|kversionswitchdaemon|repsvr|wps\w*)\.exe|WPS Office)'
function Test-PlainFolder([string]$Path) {
    if ($Path -notmatch '^[A-Za-z]:\\' -or [IO.DriveInfo]::new($Path.Substring(0,3)).DriveType -ne 'Fixed') {throw "Expected local directory: $Path"}
    $cursor=$Path.Substring(0,3)
    foreach ($part in $Path.Substring(3).Split('\')) {
        $cursor=[IO.Path]::Combine($cursor,$part)
        try {$flags=[IO.File]::GetAttributes($cursor)}
        catch [IO.FileNotFoundException],[IO.DirectoryNotFoundException] {return $false}
        if (($flags -band [IO.FileAttributes]::ReparsePoint) -or !($flags -band [IO.FileAttributes]::Directory)) {
            throw "Expected plain directory: $cursor"
        }
    }
    return $true
}
# No following symlinks or opening documents, backups, cloud files or cache bodies.
function Assert-Data([string]$Path,[string]$Relative) {
    foreach ($item in [IO.DirectoryInfo]::new($Path).EnumerateFileSystemInfos()) {
        $name=$item.Name
        $rel="$Relative\$name"
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {throw "Untrusted link: $($item.FullName)"}
        if ($item.Attributes -band [IO.FileAttributes]::Directory) {
            if ($rel -match '^wps\\addons\\' -and
                !'wps\addons\data\win-i386\kconfigcenter\kccsdkdb\kccsdkpriortydb\'.StartsWith("$rel\",[StringComparison]::OrdinalIgnoreCase)) {
                throw "Unexpected plugin directory: $($item.FullName)"
            }
            if ($name -match '^(?:\d+\.\d+\.\d+\.\d+|pool|plgindex|plugins?|repair|update|diffbase|startup|addins?)$') {
                throw "Unexpected application directory: $($item.FullName)"
            }
            Assert-Data $item.FullName $rel
        } elseif ($rel -match '^office6\\skinsv3\\(wps|et|wpp)skinusage\.ini$' -and $item.FullName -eq "$roaming\Kingsoft\$rel") {
            if ($item.Length -gt 256 -or [IO.File]::ReadAllText($item.FullName) -cnotmatch '\A\[Usage\]\r?\nUsage=\d{4}-\d\d-\d\d \d\d::\d\d::\d\d\r?\n?\z') {
                throw 'Unexpected skin usage data'
            }
        } elseif ($rel -notmatch '^wps\\addons\\data\\win-i386\\kconfigcenter\\kccsdkdb\\kccsdkpriortydb\\mdbx\.(dat|lck)$' -and
            $rel -notmatch '^office6\\(autoinputtips\\help\.dat|cache\\(12_2_0_23196bin(wps|wpsoffice|et|wpp)cache\.merge|\d+\.(keys|values))|configs\\configure2|domain\\domain_[a-f0-9]+\.cfg|kccsdkbak\\bak~?\\mdbx\.dat|log\\(k?log(index|data)|.+\.klogz?)|official\\wpsofficialsettings\.cfg|synccfg\\.+\.cfg|synccfg\\default\\head\\workarea\.cfg\.lock|templates\\wps\\en_US\\Normal\.dotm|backup\\((wps|wpp|et)_\d+\.bk|.+\.(docx?|xlsx?|pptx?|bak|tmp)|.+\.(doc\.[a-f0-9]{32}\.\d{17}\.wps|xls\.[a-f0-9]{32}\.\d{17}\.et|ppt\.[a-f0-9]{32}\.\d{17}\.dps)))$') {
            throw "Unexpected external file: $($item.FullName)"
        }
    }
}
$roaming=[Environment]::GetFolderPath('ApplicationData','DoNotVerify')
$local=[Environment]::GetFolderPath('LocalApplicationData','DoNotVerify')
$roots=@($roaming,$local,"$([Environment]::GetFolderPath('UserProfile'))\AppData\LocalLow",
    [Environment]::GetFolderPath('CommonApplicationData'),[Environment]::GetFolderPath('ProgramFiles'),
    [Environment]::GetFolderPath('ProgramFilesX86'))
foreach ($root in $roots) {
    $dir="$root\Kingsoft"
    if (!(Test-PlainFolder $dir)) {continue}
    foreach ($entry in [IO.DirectoryInfo]::new($dir).EnumerateFileSystemInfos()) {
        if (($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $entry -isnot [IO.DirectoryInfo]) {
            throw "Unexpected file or link: $($entry.FullName)"
        }
        if ($entry.Name -eq 'WPS Cloud Files' -and $root -eq $local) {continue}
        if ($entry.Name -notin 'office6','wps') {throw "Unapproved installation or directory: $($entry.FullName)"}
        Assert-Data $entry.FullName $entry.Name
    }
}
foreach ($folder in 'Startup','CommonStartup') {
    $path=[Environment]::GetFolderPath($folder,'DoNotVerify')
    if (Test-PlainFolder $path) {
        foreach ($entry in [IO.DirectoryInfo]::new($path).EnumerateFileSystemInfos()) {
            if ($entry.Name -match $vendor) {throw "Unexpected startup entry: $($entry.FullName)"}
        }
    }
}
$taskService=New-Object -ComObject Schedule.Service
$taskService.Connect()
foreach ($task in $taskService.GetFolder('\').GetTasks(1)) {
    if ($task.Name -match $vendor -or $task.Definition.Actions.XmlText -match $vendor) {throw "Unexpected task: $($task.Path)"}
}

function Assert-String($Key,$Name,$Expected) {
    $kind=$Key.GetValueKind($Name)
    $actual=$Key.GetValue($Name,$null,'DoNotExpandEnvironmentNames')
    if ($kind -ne 'String' -or $actual -cne $Expected) {
        throw "$($Key.Name)\$Name expected String '$Expected', got $kind '$actual'"
    }
}
function Assert-Registry($Hive,$View) {
    $reg=[Microsoft.Win32.RegistryKey]::OpenBaseKey($Hive,$View)
    $cv='Software\Microsoft\Windows\CurrentVersion'
    $absent=@("$cv\Uninstall\Kingsoft Office","$cv\Uninstall\WPS Office",'Software\Kingsoft\Office\clientInfo','Software\Kingsoft\WPS Office',
        "$cv\App Paths\wpsupdate.exe","$cv\App Paths\kversionswitchdaemon.exe","$cv\App Paths\ksolaunch.exe",
        "$office\wpsupdate","$office\update","$office\repair",
        'Software\Classes\KWPS.Application','Software\Classes\KET.Application','Software\Classes\KWPP.Application')
    if ($Hive -eq 'LocalMachine') {$absent+='Software\Kingsoft\Office';$absent+='SYSTEM\CurrentControlSet\Services\wpscloudsvr'}
    try {
        foreach ($path in $absent) {
            $key=$reg.OpenSubKey($path)
            if ($key) {$key.Dispose();throw "Unexpected $View $Hive\$path"}
        }
        foreach ($path in "$cv\Run","$cv\RunOnce","$cv\Policies\Explorer\Run","$office\Common",
            "$office\Common\updateinfo","$office\plugins","$office\plugins\kpluginmgr","$office\Common\kdcinfoc\sdkpath",'Software\Kingsoft\Office') {
            $key=$reg.OpenSubKey($path)
            if (!$key) {continue}
            try {
                if ($path -eq "$office\plugins") {
                    foreach ($part in $key.GetSubKeyNames()) {
                        if ($part -notin 'gdpr','GrabScreen','kaccountsdk','kaiwpp','kconfigcentersdk','kpluginmgr',
                            'kpromeworkarea','officespace','protecteyes','workarea','kskincenter') {
                            throw "Unexpected plugin key: $($key.Name)\$part"
                        }
                    }
                }
                if ($path -eq 'Software\Kingsoft\Office') {
                    foreach ($part in $key.GetSubKeyNames()) {
                        if ($part -match '^\d+(\.\d+)+$' -and $part -ne '6.0') {throw "Unexpected version: $($key.Name)\$part"}
                    }
                }
                if ($path -eq "$office\plugins\kpluginmgr" -and $key.SubKeyCount) {throw "Unexpected subkey in $($key.Name)"}
                foreach ($name in $key.GetValueNames()) {
                    if ($path.StartsWith($cv)) {
                        if ($name -notmatch $vendor -and $key.GetValue($name) -notmatch $vendor) {continue}
                    } elseif ($path -eq "$office\Common\updateinfo") {
                        if ($name -eq 'ForceUpdateOnStart') {
                            Assert-String $key $name 'true'
                            $script:updateStatus='requested'
                            continue
                        }
                    } elseif ($path -eq "$office\plugins") {
                        throw "Unexpected plugin value: $($key.Name)\$name"
                    } elseif ($path -eq "$office\Common\kdcinfoc\sdkpath") {
                        if ($name -eq 'version') {Assert-String $key $name '12.2.0.23196';continue}
                        if ($name -eq 'path') {
                            if ($previous -and $Hive -eq 'CurrentUser' -and $key.GetValue('path') -ceq $previous) {
                                Assert-String $key path $previous
                                Assert-String $key version '12.2.0.23196'
                                $script:migrate=$true
                            } else {Assert-String $key path $sdkFile}
                            continue
                        }
                    } elseif ($path -eq "$office\plugins\kpluginmgr") {
                        if ($name -eq 'forBiddenHost') {Assert-String $key $name $required[$path][$name];continue}
                    } elseif ($name -notmatch '^(InstallRoot|LocationRoot|SpecifyAppDataPath|Version|PersonalVersionNumber|InstallType|UpdatePath|PluginPath)$') {continue}
                    throw "Unexpected $View $($key.Name)\$name"
                }
            } finally {$key.Dispose()}
        }
    } finally {$reg.Dispose()}
}
foreach ($view in 'Registry32','Registry64') {
    foreach ($hive in 'CurrentUser','LocalMachine') {Assert-Registry $hive $view}
}
$cu=[Microsoft.Win32.Registry]::CurrentUser
# The native skin selector reads exactly one local account and two built-in skins.
# No arbitrary plugin attributes, accounts, resource paths or web skins.
$branch=@($skin,"$skin\users","$skin\users\default",$last)
foreach ($path in $branch) {
    $key=$cu.OpenSubKey($path)
    if (!$key) {continue}
    try {
        foreach ($child in $key.GetSubKeyNames()) {
            if ("$path\$child" -notin $branch) {throw "Unexpected skin subkey: $path\$child"}
        }
        foreach ($name in $key.GetValueNames()) {
            $value=$key.GetValue($name,$null,'DoNotExpandEnvironmentNames')
            if ($key.GetValueKind($name) -eq 'String') {
                if ($path -eq $skin -and $name -eq 'followSystem' -and $value -cin 'true','false') {continue}
                if ($path -eq $last -and $name -eq 'lastSkin' -and $value -cin '2018white','2018white_dark') {continue}
            }
            throw "Unexpected skin setting: $path\$name"
        }
    } finally {$key.Dispose()}
}
$existing=$cu.OpenSubKey('Software\Kingsoft\Office')
if (!$existing -and $LocalSettings) {
    foreach ($path in $required.Keys) {
        $key=$cu.CreateSubKey($path)
        try {
            foreach ($name in $required[$path].Keys) {
                if ($name -notin $key.GetValueNames()) {$key.SetValue($name,$required[$path][$name],'String')}
            }
        } finally {$key.Dispose()}
    }
}
if ($existing) {$existing.Dispose()}
foreach ($path in $required.Keys) {
    $key=$cu.OpenSubKey($path)
    try {
        foreach ($name in $required[$path].Keys) {
            if (!$key -or $name -notin $key.GetValueNames()) {
                throw "HKCU\$path\$name expected String '$($required[$path][$name])', missing. Use -LocalSettings only on a clean profile."
            }
            Assert-String $key $name $required[$path][$name]
        }
    } finally {if ($key) {$key.Dispose()}}
}
if ($migrate) {
    # Only an in-place Scoop revision change, after both file and state checks.
    $key=$cu.OpenSubKey($sdk,$true)
    try {
        Assert-String $key path $previous
        $key.SetValue('path',$sdkFile,'String')
        Assert-String $key path $sdkFile
    } finally {$key.Dispose()}
}
if ($LocalSettings) {
    # Without a starting skin, WPS skips system detection on its first cold start.
    foreach ($path in $last,$skin) {
        $name,$initial=if ($path -eq $last) {'lastSkin','2018white'} else {'followSystem','true'}
        $key=$cu.CreateSubKey($path)
        try {
            if ($name -notin $key.GetValueNames()) {$key.SetValue($name,$initial,'String')}
        } finally {$key.Dispose()}
    }
}
$updateStatus
