param([int]$Version=0,[string]$Notes,[string]$GameRoot,[switch]$BuildOnly,[switch]$Resume)
. "$PSScriptRoot/../Player/Common.ps1"
$source=(Resolve-Path "$PSScriptRoot/..").Path
Set-Location -LiteralPath $source
if (!$GameRoot -and (Test-Path 'publisher.local')) {$GameRoot=[IO.File]::ReadAllText("$source/publisher.local").Trim()}
if (!$GameRoot) {$GameRoot=(Read-Host 'Folder containing FullThrottle.exe').Trim('"')}
CheckGame $GameRoot
$utf8=[Text.UTF8Encoding]::new($false)
$menu=[IO.File]::ReadAllText("$source/Menu/main.lua")
if ($menu -notmatch 'Ready v([0-9]+) ') {throw 'Menu version missing.'}
$current=[int]$Matches[1]
if (!$Version) {
    $suggest=if (Test-Path "dist/v$current"){ $current+1 } else {$current}
    $choice=Read-Host "Release number (Enter for $suggest)"
    $Version=if($choice){[int]$choice}else{$suggest}
}
if ($Version -lt $current -or $Version -gt 999999) {throw 'Invalid release number.'}
if (!$Notes) {$Notes=Read-Host "What's new in v$Version?"}
if ([string]::IsNullOrWhiteSpace($Notes)) {throw 'Release notes required.'}
$tag="v$Version"
$release="$source/dist/$tag"
$folder="$release/F6Garage"
if (!$Resume) {
    if (Test-Path -LiteralPath $release) {throw 'Already built. To continue an interrupted upload use -Resume.'}
    $menu=$menu.Replace("Ready v$current ","Ready v$Version ").Replace("v>$current ","v>$Version ")
    [IO.File]::WriteAllText("$source/Menu/main.lua",$menu,$utf8)
    & "$PSScriptRoot/Build.ps1" -GameRoot $GameRoot -Version $Version
}
$m=CheckManifest $folder $Version
foreach ($f in $m.files) {if ((FileHash "$folder/$($f.name)") -ne $f.sha256) {throw 'Staged files changed. Rebuild.'}}
if ((FileHash "$folder/main.lua") -ne (FileHash "$source/Menu/main.lua")) {throw 'Menu differs from build.'}
foreach ($file in @("F6-Garage-Setup-$tag.exe","F6-Garage-$tag.zip")) {
    if ((Get-Content -LiteralPath "$release/SHA256SUMS.txt") -notcontains "$(FileHash "$release/$file")  $file") {throw "Rebuild required for $file"}
}
if ($BuildOnly) {return}
$gh=if (Test-Path "$source/../F6-tools/gh.exe") {"$source/../F6-tools/gh.exe"} else {(Get-Command gh.exe).Source}
function GitHub {
    $result=& $gh @args
    if ($LASTEXITCODE) {throw "GitHub failed at $($args[0]). No further steps taken."}
    $result
}
$ErrorActionPreference="Continue"
& $gh auth status --hostname github.com 2>$null 1>$null
$ErrorActionPreference="Stop"
if ($LASTEXITCODE) {GitHub auth login --hostname github.com --git-protocol https --web}
if ((GitHub api user --jq .login) -ne $Repo.Split('/')[0]) {throw 'Sign into the publishing account first.'}
Write-Host "Public release at https://github.com/$Repo/releases/tag/$tag"
Write-Host "$Notes"
Write-Host 'Includes source, menu, both bike packs and 14 preview images. No DLLs or game binaries.'
if ((Read-Host 'Publish publicly now? [y/N]') -ne 'y') {Write-Host 'Kept local build.';return}
$api="repos/$Repo"
$ErrorActionPreference="Continue"
& $gh api $api --silent 2>$null 1>$null
$ErrorActionPreference="Stop"
if ($LASTEXITCODE) {GitHub api user/repos -X POST -f name=F6-Garage -F private=false -F auto_init=true -f 'description=Full Throttle F6 Garage | Discord @jitlip' --silent}
$branch=GitHub api $api --jq .default_branch
$head=GitHub api "$api/commits/$branch" --jq .sha
$baseTree=GitHub api "$api/git/commits/$head" --jq .tree.sha
$allowed=@('README.md','Publish.cmd','Menu/main.lua','.gitignore','.gitattributes','Publisher/Release.ps1','Publisher/Build.ps1','Publisher/Signing.ps1','Publisher/Setup.cs','Player/Common.ps1','Player/Launcher.ps1','Player/public.xml','Player/Install.cmd','Player/Play.cmd','Player/Restore.cmd')
$tree=foreach ($n in $allowed) {
    $content=[IO.File]::ReadAllText("$source/$n")
    if ($content -match '(?i)[A-Z]:[\\/]Users[\\/]|gh[pousr]_[a-zA-Z0-9]{20}|<D>[a-z0-9+/]{12}|-----BEGIN [A-Z ]*PRIVATE KEY-----') {throw "Review $n before publishing"}
    [ordered]@{path=$n;mode='100644';type='blob';content=$content}
}
$payload="$release/tree.json"
[IO.File]::WriteAllText($payload,(@{base_tree=$baseTree;tree=@($tree)}|ConvertTo-Json -Depth 6 -Compress),$utf8)
$treeSHA=GitHub api "$api/git/trees" --input $payload --jq .sha
$commit=GitHub api "$api/git/commits" -f "message=F6 Garage $tag" -f "tree=$treeSHA" -f "parents[]=$head" --jq .sha
GitHub api "$api/git/refs/heads/$branch" -X PATCH -f "sha=$commit" --silent
$assets=@("$release/F6-Garage-Setup-$tag.exe","$release/F6-Garage-$tag.zip","$release/SHA256SUMS.txt","$folder/manifest.json","$folder/manifest.sig")
foreach ($f in $m.files) {$assets+="$folder/$($f.name)"}
$noteFile="$release/notes.txt"
[IO.File]::WriteAllText($noteFile,$Notes+[Environment]::NewLine+[Environment]::NewLine+"Download **[F6-Garage-Setup-$tag.exe](https://github.com/$Repo/releases/download/$tag/F6-Garage-Setup-$tag.exe)** and close Full Throttle. Confirm the game folder and click Install F6 Garage. Run the same installer to uninstall. Setup downloads the official UE4SS v4.0.0 runtime from GitHub and checks its SHA-256. You need your own copy of Full Throttle. The ZIP is for manual installation, and the individual assets are for updates. Discord @jitlip",$utf8)
GitHub release create $tag --repo $Repo --draft --target $commit --title "F6 Garage $tag" --notes-file $noteFile @assets
$count=GitHub release view $tag --repo $Repo --json assets --jq '.assets | length'
if ([int]$count -ne $assets.Count) {throw 'Draft missing assets. Inspect it before publishing.'}
GitHub release edit $tag --repo $Repo --draft=false --latest
GitHub release view $tag --repo $Repo --json url --jq .url
Write-Host "Published $tag."

