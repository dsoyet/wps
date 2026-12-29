param(
    [Parameter(Mandatory,Position=0)][ValidateSet('wps','et','wpp')][string]$Editor,
    [Parameter(Position=1)][string]$Document,
    [switch]$LocalSettings
)
$ErrorActionPreference='Stop'
$dir=Join-Path $PSScriptRoot office6
$exe=Get-Item -LiteralPath "$dir\$Editor.exe"
$launch=@{FilePath=$exe.FullName; WorkingDirectory=$dir}
if ($Document) {
    $file=Get-Item -LiteralPath $Document
    if ($file.PSIsContainer -or $file.Extension -notin '.doc','.docx','.xls','.xlsx','.ppt','.pptx') {
        throw 'Expected a local Office document'
    }
    $launch.ArgumentList='"'+$file.FullName+'"'
}
if ($LocalSettings) {
    $base='Software\Kingsoft\Office\6.0'
    $settings=@{
        "$base\Common"=@{modopsend='false'; disableGlobalInfoCollect='1'}
        "$base\plugins\kpluginmgr"=@{forBiddenHost='ksomisc;wps;et;wpp;wpsoffice;wpscenter;pdf;wpspdf'}
    }
    foreach ($key in $settings.Keys) {
        $reg=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($key)
        if (!$reg) {continue}
        try {
            foreach ($name in $settings[$key].Keys) {
                if ($name -in $reg.GetValueNames() -and ($reg.GetValueKind($name) -ne 'String' -or
                    $reg.GetValue($name) -cne $settings[$key][$name])) {throw "Conflicting user setting: $name"}
            }
        } finally {$reg.Dispose()}
    }
    foreach ($key in $settings.Keys) {
        $reg=[Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($key)
        try {
            foreach ($name in $settings[$key].Keys) {
                if ($name -notin $reg.GetValueNames()) {$reg.SetValue($name,$settings[$key][$name],'String')}
            }
        } finally {$reg.Dispose()}
    }
}
Start-Process @launch
