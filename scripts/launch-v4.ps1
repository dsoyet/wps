# Shared by the three entry points. Keep Scoop's junction outside the guard's paths.
param([Parameter(Mandatory)][ValidateSet('wps','et','wpp')][string]$Editor,[string]$Document)
$ErrorActionPreference='Stop'
try {
    if ($args.Count) {throw 'Pass at most one local document'}
    $root=Get-Item -LiteralPath $PSScriptRoot
    if ($root.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        $version=Join-Path $root.Parent.FullName '12.2.0.23196-pinned.5'
        if ($root.Name -ne 'current' -or $root.LinkType -ne 'Junction' -or
            @($root.Target).Count -ne 1 -or $root.Target[0] -ne $version) {
            throw 'Unexpected Scoop link'
        }
        $root=Get-Item -LiteralPath $version
    }
    $entry=Join-Path $root.FullName 'Guard\start-pinned.ps1'
    if ((Get-FileHash -LiteralPath $entry).Hash -ne 'A2E30D71324E47B365A66FBBB7729B5E98F9A98E2A488A5826AACDFFA5011D97') {
        throw 'Unexpected guard entry point'
    }
    $options=@{Candidate=(Join-Path $root.FullName 'Suite')}
    # Existing accounts still have to pass all required settings checks.
    if ((Test-Path -LiteralPath 'HKCU:\Software\Kingsoft\Office') -or
        (!(Test-Path -LiteralPath "$env:APPDATA\Kingsoft") -and !(Test-Path -LiteralPath "$env:LOCALAPPDATA\Kingsoft"))) {
        $options.LocalSettings=$true
    }
    if ($Document) {
        $path=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Document)
        & $entry @options -Editor $Editor -Document $path
    } else {
        # With the web homepage removed, direct EXE startup can leave an empty workspace.
        # Use the native taskbar action for the selected editor after the same full preflight.
        $result=& $entry @options
        if (($result | ConvertFrom-Json).result -ne 'verified') {throw 'Preflight did not verify the suite'}
        $bin=Join-Path $options.Candidate 'office6'
        Start-Process -FilePath "$bin\wps.exe" -WorkingDirectory $bin -ArgumentList (
            "/prometheus /nostartpage /newFromJumplist=$Editor /from=taskbar_new_$Editor"
        )
        $result
    }
} catch {
    [Console]::Error.WriteLine("Launch refused: $($_.Exception.Message)")
    exit 1
}
