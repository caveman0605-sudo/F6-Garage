$ErrorActionPreference='Stop'
$keyInfo=[Security.Cryptography.CspParameters]::new(24)
$keyInfo.KeyContainerName='F6Garage-Releases-01'
$keyInfo.Flags=[Security.Cryptography.CspProviderFlags]::UseNonExportableKey
$key=[Security.Cryptography.RSACryptoServiceProvider]::new(3072,$keyInfo)
$key.PersistKeyInCsp=$true
$public=$key.ToXmlString($false)
$pub="$PSScriptRoot/../Player/public.xml"
if (Test-Path -LiteralPath $pub) {
    if ($public -ne [IO.File]::ReadAllText($pub)) {throw 'This Windows account does not have the matching release key.'}
} else { [IO.File]::WriteAllText($pub,$public) }
