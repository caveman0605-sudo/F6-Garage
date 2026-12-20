param([Parameter(Mandatory=$true)][string]$GameRoot,[Parameter(Mandatory=$true)][int]$Version)
. "$PSScriptRoot/../Player/Common.ps1"
. "$PSScriptRoot/Signing.ps1"
CheckGame $GameRoot
$source=(Resolve-Path "$PSScriptRoot/..").Path
$release="$source/dist/v$Version"
$folder="$release/F6Garage"
if (Test-Path -LiteralPath $release) {throw 'Version already built. Use a new version or move the existing build aside.'}
$menu=Get-Content "$source/Menu/main.lua" -Raw -Encoding UTF8
if (!$menu.Contains("Ready v$Version ") -or !$menu.Contains("v>$Version ")) {throw 'Version mismatch in menu source.'}
New-Item -ItemType Directory -Path $folder -Force|Out-Null
foreach ($name in 'Common.ps1','Launcher.ps1','Play.cmd','Restore.cmd','Install.cmd','public.xml') {
    Copy-Item -LiteralPath "$source/Player/$name" -Destination $folder
}
Copy-Item -LiteralPath "$source/README.md" -Destination $folder
$files=foreach ($n in ($Paths.Keys|Sort-Object)) {
    $src=if ($n -eq 'main.lua') {"$source/Menu/main.lua"} else {Join-Path $GameRoot $Paths[$n]}
    Copy-Item -LiteralPath $src -Destination "$folder/$n"
    $f=Get-Item -LiteralPath "$folder/$n"
    [ordered]@{name=$n;size=$f.Length;sha256=(FileHash $f.FullName)}
}
$meta=[ordered]@{schema=1;repo=$Repo;version=$Version;game=$GameHash;files=@($files)}
[IO.File]::WriteAllText("$folder/manifest.json",($meta|ConvertTo-Json -Depth 5))
$bytes=[IO.File]::ReadAllBytes("$folder/manifest.json")
[IO.File]::WriteAllBytes("$folder/manifest.sig",$key.SignData($bytes,'SHA256'))
$key.Dispose()
$null=CheckManifest $folder $Version
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip="$release/F6-Garage-v$Version.zip"
[IO.Compression.ZipFile]::CreateFromDirectory($folder,$zip,[IO.Compression.CompressionLevel]::Optimal,$true)

$compiler=Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$setup="$release/F6-Garage-Setup-v$Version.exe"
$zipPath=[IO.Path]::GetFullPath($zip)
$setupPath=[IO.Path]::GetFullPath($setup)
$pubPath=[IO.Path]::GetFullPath("$source/Player/public.xml")
$codePath=[IO.Path]::GetFullPath("$source/Publisher/Setup.cs")
& $compiler /nologo /target:winexe "/out:$setupPath" /r:System.Web.Extensions.dll /r:System.IO.Compression.dll "/resource:$zipPath,Garage.zip" "/resource:$pubPath,public.xml" $codePath
if ($LASTEXITCODE -ne 0) {throw 'Setup build failed.'}
$checks=@("$((FileHash $zip))  F6-Garage-v$Version.zip","$((FileHash $setup))  F6-Garage-Setup-v$Version.exe")
[IO.File]::WriteAllLines("$release/SHA256SUMS.txt",$checks)
Write-Host "Verified v$Version in $release"
