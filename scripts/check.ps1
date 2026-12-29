param([Parameter(Mandatory)][string]$Path)
$ErrorActionPreference='Stop'
$lock=Get-Content "$PSScriptRoot\..\profiles\installer.json" -Raw | ConvertFrom-Json
$file=Get-Item -LiteralPath $Path
if ($file.Length -ne $lock.bytes -or (Get-FileHash -LiteralPath $file.FullName).Hash -ne $lock.sha256) {throw 'Installer fingerprint mismatch'}
$sig=Get-AuthenticodeSignature -LiteralPath $file.FullName
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Thumbprint -ne $lock.thumbprint -or $file.VersionInfo.ProductVersion -ne $lock.version) {throw 'Invalid signature or version'}
$lock | ConvertTo-Json
