$ErrorActionPreference='Stop'
if ($env:COMPUTERNAME -ne 'WPS-LAB' -or [Environment]::Is64BitProcess) {throw 'Use lab x86'}
$b="$env:LOCALAPPDATA\Kingsoft\WPS Office\12.2.0.23196\office6"
$runtime=Join-Path $b 'krt.dll'
if ((Get-FileHash -LiteralPath $runtime).Hash -ne '332E4117EAA6BC0D86F58D880CB413639D140D3FFFAC02F55CCFC9C35B1DB145') {throw 'Unexpected runtime'}
$env:PATH="$b;$env:PATH"
Add-Type @"
using System.Runtime.InteropServices;
public class Feature {
 [DllImport(@"$runtime", EntryPoint="?support@kcmc@krt@@YA_NPBD@Z", ExactSpelling=true, CallingConvention=CallingConvention.Cdecl)]
 [return: MarshalAs(UnmanagedType.I1)]
 public static extern bool support(string key);
}
"@
foreach ($name in 'IntranetVersion','EnableAccount','EnableCloudDocs','Update','OnlineWithoutCloudDoc','WpsAssistOnlineTemplate','PluginDownloadRquestForPlg','IntranetPluginsVersion','PluginsPlatformV1','OnlinePlugin','GlobalInfoCollect','IntranetDrive','UnknownLabKey') {
    "$name $([Feature]::support($name))"
}
