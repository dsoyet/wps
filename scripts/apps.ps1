# Called by trim.ps1 with the pinned apps.json document. Only WPS-owned
# subtrees are removed. Shared keys are changed one exact value at a time.
function Invoke-AppRules([ValidateSet('inspect','backup','apply','restore')]$mode) {
    $cu=[Microsoft.Win32.Registry]::CurrentUser
    $lm=[Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine','Registry32')
    $cap='SOFTWARE\kingsoft\Office\6.0\wpsoffice\Capabilities'
    $install=[Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine','Registry64').OpenSubKey('Software\Kingsoft\Office\6.0\Common')
    if ($install.GetValue('InstallRoot') -ne "$office\$version" -or $install.GetValue('Architecture') -ne 'x86' -or
        $lm.OpenSubKey('SOFTWARE\RegisteredApplications').GetValue('WPS Office') -ne $cap -or
        $lm.OpenSubKey($cap).GetValue('ApplicationName') -cne 'WPS Office') {throw 'Unexpected WPS capabilities'}
    $bin="$office\$version\office6"
    $writeApps=$mode -in 'apply','restore'
    $classesKey=$cu.OpenSubKey('Software\Classes',$writeApps)
    $fileExts='Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts'
    # The profile captures each original REG_SZ and empty leaf. Only Explorer's
    # optional zero-length REG_NONE registrations vary between fresh sessions.
    $trees=@($appRules.classes)
    $extensions=@(
        @{ext='pdf';prog='KWPS.PDF.9';associated=$true}
        @{ext='epub';prog='KWPS.EPUB.9'}
        @{ext='mobi';prog='KWPS.MOBI.9'}
    )
    foreach ($pic in $appRules.photos) {
        $prog="WPS.PIC.$($pic.ext)"
        $extensions+=@{ext=$pic.ext;prog=$prog;associated=$pic.associated}
        $cmd='"'+$bin+'\photolaunch.exe" /photo /view'+(' '*$pic.spaces)+'"%1"'
        $trees+=@{root=$prog; keys=@(
            @{key='';values=@()}
            @{key='DefaultIcon';values=@(@{name='';value="$bin\addons\photo\photo.dll,$($pic.icon)"})}
            @{key='shell';values=@()}
            @{key='shell\open';values=@(@{name='FriendlyAppName';value='WPS Photos'})}
            @{key='shell\open\command';values=@(@{name='';value=$cmd})}
        )}
    }
    $registered=@($classesKey.GetSubKeyNames() | Where-Object {$_ -like 'WPS.PIC.*'})
    if (@($registered | Where-Object {$_ -notin $extensions.prog}).Count) {throw 'Unexpected WPS photo registration'}
    foreach ($scope in 'LocalMachine','CurrentUser') {
        foreach ($view in 'Registry32','Registry64') {
            $hive=[Microsoft.Win32.RegistryKey]::OpenBaseKey($scope,$view)
            foreach ($parent in 'Software\Classes','Software\Microsoft\Office\Word\Addins',
                'Software\Microsoft\Office\Excel\Addins','Software\Microsoft\Office\PowerPoint\Addins') {
                $key=$hive.OpenSubKey($parent)
                if ($key -and ($key.GetSubKeyNames() -like 'KMSO2PdfPlugins.Component*')) {
                    throw "External WPS PDF add-in registered: $parent"
                }
            }
            $hive.Dispose()
        }
    }
    $present=0
    $links=@()
    $shell=New-Object -ComObject WScript.Shell
    foreach ($link in $appRules.shortcuts) {
        $folder=$shell.SpecialFolders.Item($link.folder)
        $dir=[IO.DirectoryInfo]$folder
        if (!$dir.FullName.StartsWith("$env:USERPROFILE\",[StringComparison]::OrdinalIgnoreCase)) {throw 'Expected local profile shortcuts'}
        while ($dir) {Assert-Plain $dir.FullName; $dir=$dir.Parent}
        $path=Join-Path $folder 'WPS PDF.lnk'
        $digest=$null
        if (Test-Path -LiteralPath $path) {
            Assert-Plain $path
            $shortcut=$shell.CreateShortcut($path)
            if ($shortcut.TargetPath -ne "$office\ksolaunch.exe" -or $shortcut.Arguments -cne $link.args -or
                $shortcut.IconLocation -ne "$bin\wpsofficeicon.dll,33" -or $shortcut.WorkingDirectory -ne "$office\" -or
                $shortcut.Description -cne 'Use WPS PDF to read and edit PDF files.' -or $shortcut.Hotkey -or
                $shortcut.WindowStyle -ne 1) {throw "Unexpected PDF shortcut: $path"}
            $digest=(Get-FileHash -LiteralPath $path).Hash
            $present++
        }
        $links+=@{name=$link.folder+'.lnk';path=$path;hash=$digest}
    }
    foreach ($tree in $trees) {
        if (!$classesKey.OpenSubKey($tree.root)) {continue}
        $subkeys=0
        foreach ($row in $tree.keys) {
            $name=($tree.root+'\'+$row.key).TrimEnd('\')
            $key=$classesKey.OpenSubKey($name)
            if (!$key -or $key.ValueCount -ne $row.values.Count) {throw "Unexpected class: $name"}
            $subkeys+=$key.SubKeyCount
            foreach ($item in $row.values) {
                if ($item.name -cnotin $key.GetValueNames() -or $key.GetValueKind($item.name) -ne 'String' -or
                    $key.GetValue($item.name) -cne $item.value.Replace('%office%',$office)) {throw "Unexpected value in $name"}
            }
            $key.Dispose()
        }
        if ($subkeys -ne $tree.keys.Count-1) {throw "Unexpected children of $($tree.root)"}
        $present++
    }
    $refs=@()
    $cacheRefs=@()
    foreach ($ext in $extensions) {
        $suffix='.'+$ext.ext
        $prog=$ext.prog
        $choice=$cu.OpenSubKey("$fileExts\$suffix\UserChoice")
        if ($choice -and $choice.GetValue('ProgId') -match '^(WPS\.PIC\.|KWPS\.(PDF|EPUB|MOBI)\.|Applications\\(photolaunch|wpspdf)\.exe$)') {
            throw "WPS is the active default for $suffix. Use Windows default apps before applying."
        }
        if (!$ext.associated) {
            $key=$classesKey.OpenSubKey($suffix)
            if ($key -and $key.GetValue('') -eq $prog) {throw "Unexpected default for $suffix"}
            $key=$classesKey.OpenSubKey("$suffix\OpenWithProgids")
            if ($suffix -notin '.epub','.mobi' -and $key -and $prog -in $key.GetValueNames()) {
                throw "Unexpected WPS registration for $suffix"
            }
        }
        $refs+=@{base=$lm;path="$cap\FileAssociations";name=$suffix;value=$prog}
        if ($ext.associated) {$refs+=@{base=$classesKey;path=$suffix;name='';value=$prog}}
        if ($ext.associated -or $suffix -in '.epub','.mobi') {
            $refs+=@{base=$classesKey;path="$suffix\OpenWithProgids";name=$prog;value=''}
        }
        $content="$fileExts\$suffix\OpenWithProgids"
        $entry=$cu.OpenSubKey($content)
        if ($entry -and $prog -in $entry.GetValueNames()) {
            if ($entry.GetValueKind($prog) -ne 'None' -or $entry.GetValue($prog).Length) {throw "Unexpected Explorer value $prog"}
            $cacheRefs+=$prog
        }
    }
    foreach ($ref in $refs) {
        $key=$ref.base.OpenSubKey($ref.path,$writeApps)
        if (!$key) {throw "Missing association key: $($ref.path)"}
        if ($ref.name -in $key.GetValueNames()) {
            if ($key.GetValueKind($ref.name) -ne 'String' -or $key.GetValue($ref.name) -cne $ref.value) {
                throw "Unexpected association: $($ref.path) $($ref.name)"
            }
            $present++
        }
        $key.Dispose()
    }
    $original=$present -eq ($links.Count+$trees.Count+$refs.Count)
    if (!$original -and ($present -or $cacheRefs.Count)) {throw 'Mixed PDF/Photos registration state'}
    $stored="$box\apps.zip"
    if ($mode -eq 'backup') {
        if (!$original) {throw 'Original WPS registrations required'}
        $zip=[IO.Compression.ZipFile]::Open("$stored.tmp",'Create')
        try {
            foreach ($link in $links) {
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$link.path,$link.name)
            }
            $writer=[IO.StreamWriter]::new($zip.CreateEntry('state.json').Open())
            try {
                $writer.Write((@{links=$links;explorer=$cacheRefs;office=$office} | ConvertTo-Json -Depth 4 -Compress))
            } finally {$writer.Dispose()}
        } finally {$zip.Dispose()}
        [IO.File]::Move("$stored.tmp",$stored)
        return
    }
    if (!(Test-Path -LiteralPath $stored)) {
        if (!$original -or $writeApps) {throw 'Missing PDF/Photos backup'}
        return 'original'
    }
    Assert-Plain $stored
    $zip=[IO.Compression.ZipFile]::OpenRead($stored)
    try {
        $reader=[IO.StreamReader]::new($zip.GetEntry('state.json').Open())
        try {$meta=$reader.ReadToEnd() | ConvertFrom-Json} finally {$reader.Dispose()}
        if ($meta.office -cne $office -or $zip.Entries.Count -ne 3 -or $meta.links.Count -ne 2) {throw 'Unexpected PDF backup'}
        foreach ($link in $links) {
            $old=@($meta.links | Where-Object {$_.name -ceq $link.name -and $_.path -ceq $link.path})
            if ($old.Count -ne 1 -or $old[0].hash -ne (Get-Digest ($zip.GetEntry($link.name).Open())) -or
                ($original -and $link.hash -ne $old[0].hash)) {throw "PDF backup mismatch: $($link.name)"}
        }
        foreach ($prog in $meta.explorer) {
            if ($prog -cnotin $extensions.prog) {throw 'Invalid Explorer backup'}
        }
        if ($original -and ($cacheRefs.Count -ne $meta.explorer.Count -or @($cacheRefs | Where-Object {$_ -notin $meta.explorer}).Count)) {
            throw 'Changed Explorer registrations'
        }
        if ($mode -eq 'inspect') {
            if ($original) {return 'original'}
            return 'trimmed'
        }
        if (($mode -eq 'apply') -ne $original) {return}
        foreach ($ref in $refs) {
            $key=$ref.base.OpenSubKey($ref.path,$true)
            if ($original) {$key.DeleteValue($ref.name)} else {$key.SetValue($ref.name,$ref.value,'String')}
            Record "$($key.Name) [$($ref.name)]" $mode
            $key.Dispose()
        }
        foreach ($ext in $extensions) {
            if ($ext.prog -notin $meta.explorer) {continue}
            $path="$fileExts\.$($ext.ext)\OpenWithProgids"
            if ($original) {
                $key=$cu.OpenSubKey($path,$true)
                $key.DeleteValue($ext.prog)
            } else {
                $key=$cu.CreateSubKey($path)
                $key.SetValue($ext.prog,[byte[]]@(),'None')
            }
            Record "$($key.Name) [$($ext.prog)]" $mode
            $key.Dispose()
        }
        foreach ($tree in $trees) {
            if ($original) {
                $classesKey.DeleteSubKeyTree($tree.root)
            } else {
                foreach ($row in $tree.keys) {
                    $key=$classesKey.CreateSubKey(($tree.root+'\'+$row.key).TrimEnd('\'))
                    foreach ($item in $row.values) {$key.SetValue($item.name,$item.value.Replace('%office%',$office),'String')}
                    $key.Dispose()
                }
            }
            Record "HKCU\Software\Classes\$($tree.root)" $mode
        }
        foreach ($link in $links) {
            if ($original) {
                Assert-Plain $link.path
                if ((Get-FileHash -LiteralPath $link.path).Hash -ne $link.hash) {throw "Changed shortcut: $($link.path)"}
                [IO.File]::Delete($link.path)
            }
            else {[IO.Compression.ZipFileExtensions]::ExtractToFile($zip.GetEntry($link.name),$link.path,$false)}
            Record $link.path $mode
        }
    } finally {$zip.Dispose()}
}
