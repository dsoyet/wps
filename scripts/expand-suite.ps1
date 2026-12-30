# WPS International x86 23196 only. Never run either installer or any extracted code.
param(
    [Parameter(Mandatory)][string]$Installer,
    [Parameter(Mandatory)][string]$Manifest,
    [Parameter(Mandatory)][string]$Suite,
    [Parameter(Mandatory)][string]$SevenZip
)
$ErrorActionPreference='Stop'
$Installer=(Get-Item -LiteralPath $Installer).FullName
$Manifest=(Get-Item -LiteralPath $Manifest).FullName
$SevenZip=(Get-Item -LiteralPath $SevenZip).FullName
$Suite=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Suite)
$parent=[IO.Path]::GetDirectoryName($Suite)
if (!(Test-Path -LiteralPath $parent -PathType Container) -or (Test-Path -LiteralPath $Suite)) {
    throw 'Expected a new Suite directory in an existing folder'
}
$package=Get-Item -LiteralPath $Installer
if ($package.Length -ne 267308336 -or $package.VersionInfo.ProductVersion -ne '12.2.0.23196' -or
    (Get-FileHash -LiteralPath $Installer).Hash -ne '12417429E8A02E43CB089AB4A2CB449A9F15AD428AF69F1F2F5277571046DDBD') {
    throw 'Unexpected WPS installer'
}
$sig=Get-AuthenticodeSignature -LiteralPath $Installer
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Thumbprint -ne 'C2DED3FF5C28973EBD4773E6CF15BF933B707CE0') {
    throw 'Installer signature or publisher mismatch'
}
$data=[IO.File]::ReadAllBytes($Manifest)
if ((Get-FileHash -InputStream ([IO.MemoryStream]::new($data))).Hash -ne 'DC93E689B57CA043E47044FE5AFF9D8738009E5B32C8FEFC716757387A0ED1E0') {
    throw 'Unexpected runtime manifest'
}
$rows=[Text.Encoding]::UTF8.GetString($data).TrimEnd().Split([char]10)

# M19 interface and plugin registration edits, expressed as one-based source
# line numbers in this exact signed package. Retain the M28 output hashes.
$drop=@{
    'addons\kapplist\winappext\menu_winapp.xml'=4
    'setupplugincfg\setupplugin.plg'=11,35
    'res\commands\et\ongmani\CT_File.kuip'=75,76,78
    'res\commands\et\ongmani\CT_Review.kuip'=11
    'res\commands\et\ongmani\ProxyCommands.kuip'=(222..225)+(325..327)
    'res\commands\et\PopupMenu.kuip'=1041,1630,1868,1869
    'res\commands\wpp\ongmani\CT_Design.kuip'=66,68
    'res\commands\wpp\ongmani\CT_File.kuip'=76..78
    'res\commands\wpp\ongmani\CT_Review.kuip'=11
    'res\commands\wpp\ongmani\ProxyCommands.kuip'=(310..315)+(381..388)
    'res\commands\wpp\PopupMenu.kuip'=(550..554)+@(1041,1469,1688,2035,2144,2191,2192,2922)
    'res\commands\wps\ongmani\CT_File.kuip'=71..74
    'res\commands\wps\ongmani\CT_Home.kuip'=536,537,540,541,542,543
    'res\commands\wps\ongmani\CT_Review.kuip'=10,11,40,43,45,46,47,48,51
    'res\commands\wps\ongmani\CT_StudentTools.kuip'=73
    'res\commands\wps\ongmani\ProxyCommands.kuip'=(285..288)+(408..410)+(539..541)
    'res\commands\wps\PopupMenu.kuip'=460,1316,1329,1923,2116,2117,2145,2146,2169,2170,2226,2227,2305,2306,2387,2388,2629,2630,2773,2774
    'res\etcommon.kuip'=414,611,688,689,690,691,982
    'res\etongmani.kui'=121,122
    'res\wppcommon.kuip'=253,487,812,813,814,815,1011
    'res\wppentries.kuip'=2580
    'res\wppongmani.kui'=136,137
    'res\wpscommon.kuip'=324,326,401,491,754,755,756,757,897,1144
    'res\wpsongmani.kui'=61,169,170
}
function Edit-Resource($File,$Name) {
    # Keep LF, CRLF and every unrelated byte intact.
    $encoding=[Text.Encoding]::GetEncoding(28591)
    $lines=[regex]::Split($encoding.GetString([IO.File]::ReadAllBytes($File)),'(?<=\n)')
    foreach ($number in $drop[$Name]) {$lines[$number-1]=''}
    switch ($Name) {
        'res\commands\wps\ongmani\CT_Review.kuip' {$lines[48]=$lines[48].Replace('CheckSpellingToolBar','CheckSpelling')}
        'res\wpscommon.kuip' {$lines[322]=$lines[322].Replace(' idKey="SpellcheckEntry"','')}
    }
    $insert=@{'res\etongmani.kui'=150; 'res\wppongmani.kui'=162; 'res\wpsongmani.kui'=230}
    if ($insert.ContainsKey($Name)) {
        $at=$insert[$Name]-1
        foreach ($id in 'NewBlankFile','OpenFile') {$lines[$at]+="`t`t`t`t<command idQ=`"$id`"/>`n"}
    }
    [IO.File]::WriteAllText($File,($lines -join ''),$encoding)
}

function Expand-Data {
    & $SevenZip @args -bd -y | Out-Null
    if ($LASTEXITCODE -ne 0) {throw "7-Zip failed ($LASTEXITCODE)"}
}
$work=Join-Path $parent ([IO.Path]::GetRandomFileName())
$null=New-Item -ItemType Directory -Path $work
try {
    Expand-Data e $Installer -r '$EXEFILE' 'oem.ini' "-o$work"
    $payload=Join-Path $work '$EXEFILE'
    if ((Get-FileHash -LiteralPath $payload).Hash -ne 'D281FDD664CB92D393DB09847C43738D189FACC9BDD7E43F3D932C513FA018A1') {
        throw 'Unexpected inner package'
    }
    # The NSIS member contains three consecutive, independent 7z archives
    # with an eight-byte record header between archives. Extract by allowlist.
    $names=foreach ($row in $rows) {$row.Split([char]9)[0]}
    [IO.File]::WriteAllLines("$work\files.txt",[string[]]$names)
    [IO.File]::WriteAllLines("$work\control.txt",[string[]]($names | ForEach-Object {"CONTROL\$_"}))
    $inputFile=[IO.File]::OpenRead($payload)
    try {
        $buffer=[byte[]]::new(1MB)
        foreach ($section in @(@(7322126,10175005,'control'),@(17497139,203739273,'files'),@(221236420,49424381,'files'))) {
            $offset,$remaining,$list=$section
            $inputFile.Position=$offset
            $outputFile=[IO.File]::Create("$work\part.7z")
            try {
                while ($remaining -gt 0) {
                    $length=$inputFile.Read($buffer,0,[Math]::Min($remaining,$buffer.Length))
                    if (!$length) {throw 'Incomplete archive'}
                    $outputFile.Write($buffer,0,$length)
                    $remaining-=$length
                }
            } finally {$outputFile.Dispose()}
            Expand-Data x "$work\part.7z" "-i@$work\$list.txt" "-o$work"
        }
    } finally {$inputFile.Dispose()}

    foreach ($row in $rows) {
        $name,$bytes,$hash=$row.Split([char]9)
        $file="$work\$name"
        if ($name -eq 'office6\cfgs\oem.ini') {$file="$work\oem.ini"}
        elseif (![IO.File]::Exists($file)) {$file="$work\CONTROL\$name"}
        $relative=$name.Substring('office6\'.Length)
        if ($drop.ContainsKey($relative)) {Edit-Resource $file $relative}
        if ([IO.FileInfo]::new($file).Length -ne [long]$bytes -or (Get-FileHash -LiteralPath $file).Hash -ne $hash) {
            throw "Unexpected runtime file: $name"
        }
        $target="$work\ready\$name"
        $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        [IO.File]::Move($file,$target)
    }
    [IO.Directory]::Move("$work\ready",$Suite)
} finally {
    if ((Resolve-Path -LiteralPath $work).Path -eq $work -and [IO.Path]::GetDirectoryName($work) -eq $parent) {
        Remove-Item -LiteralPath $work -Recurse -Force
    }
}
