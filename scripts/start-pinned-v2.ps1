# Independent v2 trust anchor. Never resolve another installation through App Paths.
param(
    [Parameter(Mandatory)][string]$Candidate,
    [ValidateSet('wps','et','wpp')][string]$Editor,
    [string]$Document,
    [switch]$LocalSettings
)
$ErrorActionPreference='Stop'
$worker="$PSScriptRoot\verify-portable.ps1"
$expected='EA2AFC1FABD78BDBD8E0752E25CB388FE746AE970B0D8A22D4378E16503AF923'
if ([IO.File]::GetAttributes($worker) -band [IO.FileAttributes]::ReparsePoint) {throw "Reparse point: $worker"}
$actual=(Get-FileHash -LiteralPath $worker).Hash
if ($expected -ne $actual) {throw "$worker expected SHA256 $expected, got $actual"}
# A virtualized overlay must never silently shadow a protected deployment.
if ($Candidate -ieq "$env:ProgramFiles\WPSLab28\Suite") {
    $local=[Environment]::GetFolderPath('LocalApplicationData','DoNotVerify')
    if ($local -notmatch '^[A-Za-z]:\\') {throw 'Unknown local application data path'}
    $path=$local.Substring(0,3)
    $parts=$local.Substring(3).Split('\') + @('VirtualStore','Program Files','WPSLab28')
    foreach ($part in $parts) {
        $path=[IO.Path]::Combine($path,$part)
        try {$flags=[IO.File]::GetAttributes($path)}
        catch [IO.FileNotFoundException],[IO.DirectoryNotFoundException] {break}
        if (($flags -band [IO.FileAttributes]::ReparsePoint) -or
            !($flags -band [IO.FileAttributes]::Directory) -or $path.EndsWith('\WPSLab28')) {
            throw "Launch refused: unexpected VirtualStore path $path"
        }
    }
}
foreach ($view in 'Registry32','Registry64') {
    foreach ($hive in 'CurrentUser','LocalMachine') {
        $reg=[Microsoft.Win32.RegistryKey]::OpenBaseKey($hive,$view)
        try {
            foreach ($app in 'ksomisc','kwinappinstaller','wpscenter','wpsoffice','wps','et','wpp') {
                $path="Software\Microsoft\Windows\CurrentVersion\App Paths\$app.exe"
                $key=$reg.OpenSubKey($path)
                if ($key) {
                    $key.Dispose()
                    throw "Launch refused: unexpected $view $hive\$path"
                }
            }
        } finally {$reg.Dispose()}
    }
}
& $worker @PSBoundParameters
