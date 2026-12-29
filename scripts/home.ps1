# Invoked only for minimal-local by trim.ps1. The installer uses a nonbreaking
# space in the Docs shortcut. Shell.Application preserves it on this locale.
function Invoke-HomeRules([ValidateSet('inspect','backup','apply','restore')]$Mode) {
    $archive="$box\home.zip"
    $bin="$office\$version\office6"
    $apps=[ordered]@{wps='Writer';et='Spreadsheet';wpp='Presentation'}
    $legacy=[ordered]@{
        'DesktopDirectory/WPS Office.lnk'='desktop_shortcut'
        'Programs/WPS Office.lnk'='startmenu'
        "Programs/WPS$([char]160)Docs.lnk"='external_startmenu_wps'
        'Programs/WPS Sheets.lnk'='external_startmenu_et'
        'Programs/WPS Slides.lnk'='external_startmenu_wpp'
    }
    $links=[ordered]@{}
    foreach ($location in 'DesktopDirectory','Programs') {
        $dir=[IO.DirectoryInfo][Environment]::GetFolderPath($location)
        if (!$dir.FullName.StartsWith("$env:USERPROFILE\",[StringComparison]::OrdinalIgnoreCase)) {throw 'Expected local profile shortcuts'}
        while ($dir) {Assert-Plain $dir.FullName; $dir=$dir.Parent}
        foreach ($app in $apps.Keys) {$links["$location/WPS $($apps[$app]).lnk"]=$app}
    }
    $shell=New-Object -ComObject Shell.Application
    $entries=@($legacy.Keys)+@($links.Keys)
    $saved=Test-Path -LiteralPath $archive
    $zip=$null
    $observed=@{}
    $paths=@{}
    try {
        if ($saved) {
            Assert-Plain $archive
            $zip=[IO.Compression.ZipFile]::OpenRead($archive)
            if ($zip.Entries.Count -ne $entries.Count+1) {throw 'Unexpected shortcut archive'}
            $reader=[IO.StreamReader]::new($zip.GetEntry('hashes.json').Open())
            try {$hashes=$reader.ReadToEnd()|ConvertFrom-Json} finally {$reader.Dispose()}
        }
        $changed=0
        foreach ($name in $entries) {
            $location,$leaf=$name.Split('/')
            $place=[Environment]::GetFolderPath($location)
            $path=$paths[$name]=Join-Path $place $leaf
            if ($saved -and (Get-Digest ($zip.GetEntry($name).Open())) -ne $hashes.$name) {throw "Damaged shortcut archive: $name"}
            $exists=Test-Path -LiteralPath $path
            if ($exists -eq $links.Contains($name)) {$changed++}
            if (!$exists) {continue}
            Assert-Plain $path
            $observed[$name]=(Get-FileHash -LiteralPath $path).Hash
            if ($saved -and $observed[$name] -ne $hashes.$name) {throw "Shortcut changed: $name"}
            $item=$shell.NameSpace($place).ParseName($leaf).GetLink
            if ($legacy.Contains($name)) {
                $target="$office\ksolaunch.exe"
                $arguments="/prometheus /fromksolaunch /from=$($legacy[$name])"
            } else {
                $app=$links[$name]
                $target="$bin\wps.exe"
                $arguments="/prometheus /nostartpage /newFromJumplist=$app /from=taskbar_new_$app"
            }
            if ($item.Path -ne $target -or $item.Arguments -cne $arguments) {throw "Unexpected shortcut: $name"}
        }
        if (!$saved -and $changed) {throw 'Expected original WPS shortcuts'}
        if ($Mode -eq 'inspect') {
            if (!$changed) {return 'original'}
            if ($changed -eq $entries.Count) {return 'trimmed'}
            throw 'Incomplete WPS shortcut set'
        }
        if ($Mode -eq 'backup') {
            if ($saved) {throw 'Existing shortcut archive'}
            $builder=New-Object -ComObject WScript.Shell
            $zip=[IO.Compression.ZipFile]::Open("$archive.tmp",'Create')
            foreach ($name in $legacy.Keys) {
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$paths[$name],$name)
            }
            foreach ($name in $links.Keys) {
                $app=$links[$name]
                $temp="$box\$([guid]::NewGuid()).lnk"
                $item=$builder.CreateShortcut($temp)
                $item.TargetPath="$bin\wps.exe"
                $item.Arguments="/prometheus /nostartpage /newFromJumplist=$app /from=taskbar_new_$app"
                $item.WorkingDirectory=$bin
                $item.IconLocation="$bin\$app.exe,0"
                $item.Description="New local WPS $($apps[$app]) document"
                $item.Save()
                $observed[$name]=(Get-FileHash -LiteralPath $temp).Hash
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$temp,$name)
                [IO.File]::Delete($temp)
            }
            $writer=[IO.StreamWriter]::new($zip.CreateEntry('hashes.json').Open())
            try {$writer.Write(($observed|ConvertTo-Json -Compress))} finally {$writer.Dispose()}
            $zip.Dispose()
            [IO.File]::Move("$archive.tmp",$archive)
            return
        }
        if (!$saved) {throw 'Missing shortcut backup'}
        foreach ($name in $entries) {
            $path=$paths[$name]
            $required=$links.Contains($name) -eq ($Mode -eq 'apply')
            if ($observed.ContainsKey($name) -eq $required) {continue}
            if ($required) {
                [IO.Compression.ZipFileExtensions]::ExtractToFile($zip.GetEntry($name),$path,$false)
            } else {
                Assert-Plain $path
                if ((Get-FileHash -LiteralPath $path).Hash -ne $hashes.$name) {throw "Changed shortcut: $name"}
                [IO.File]::Delete($path)
            }
            Record $path $Mode
        }
    } finally {if ($zip) {$zip.Dispose()}}
}
