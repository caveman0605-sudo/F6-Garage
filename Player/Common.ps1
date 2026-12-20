# Shared by the launcher and the release builder. Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
$Repo = 'caveman0605-sudo/F6-Garage'
$GameHash = '367C988EEC8ECCD20FA7DA89FF661A9E43EA34F756C36121042CAEEC4371FBED'
$ScriptsDir = 'FullThrottle/Binaries/Win64/ue4ss/Mods/FTGarage/Scripts'
$Paths = @{ 'main.lua' = "$ScriptsDir/main.lua" }
foreach ($stem in 'FTGarage_P','FTModels_P') {
    foreach ($ext in 'pak','utoc','ucas') { $Paths["$stem.$ext"]="FullThrottle/Content/Paks/$stem.$ext" }
}
foreach ($group in 1..3) {
    $count = if ($group -eq 1) {6} else {4}
    foreach ($i in 1..$count) { $n="bike$($group)_$i.png"; $Paths[$n]="$ScriptsDir/$n" }
}
function FileHash($File) { (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash }
function CheckGame($Root) {
    $utoc=Join-Path $Root 'FullThrottle/Content/Paks/FullThrottle-Windows.utoc'
    if (!(Test-Path -LiteralPath $utoc) -or (FileHash $utoc) -ne $GameHash) { throw 'Unsupported game build. No update applied.' }
}
function IsRunning { [bool](Get-Process -Name FullThrottle,FullThrottle-Win64-Shipping -ErrorAction SilentlyContinue) }
function InstalledVersion($Root) {
    $p=Join-Path $Root $Paths['main.lua']
    if (!(Test-Path -LiteralPath $p)) {return 0}
    $s=[IO.File]::ReadAllText($p)
    if ($s -notmatch 'Ready v([0-9]+) ') { throw 'Unknown local menu. Check your existing installation.' }
    [int]$Matches[1]
}
function CheckManifest($Folder,$Version) {
    $bytes=[IO.File]::ReadAllBytes("$Folder/manifest.json")
    $signature=[IO.File]::ReadAllBytes("$Folder/manifest.sig")
    $rsa=[Security.Cryptography.RSACryptoServiceProvider]::new()
    try {
        $rsa.FromXmlString([IO.File]::ReadAllText("$PSScriptRoot/public.xml"))
        if (!$rsa.VerifyData($bytes,'SHA256',$signature)) { throw 'Invalid release signature.' }
    } finally { $rsa.Dispose() }
    $m=[Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json
    if ($m.version -ne $Version -or $m.game -ne $GameHash -or $m.repo -ne $Repo -or $m.schema -ne 1) {throw 'Incompatible release.'}
    $seen=@{}
    foreach ($f in $m.files) {
        if (!$Paths.ContainsKey($f.name) -or $seen[$f.name] -or $f.sha256 -notmatch '^[0-9a-f]{64}$' -or $f.size -le 0 -or $f.size -gt 1073741824) {throw 'Invalid file list.'}
        $seen[$f.name]=$true
    }
    if (!$seen['main.lua'] -or $seen.Count -notin @(1,$Paths.Count)) {throw 'Incomplete release.'}
    $m
}
function ApplyFiles($Root,$Folder,$Version) {
    CheckGame $Root
    $m=CheckManifest $Folder $Version
    if ($Version -le (InstalledVersion $Root)) {throw 'Version already installed or older.'}
    $pending=@()
    foreach ($f in $m.files) {
        $dest=Join-Path $Root $Paths[$f.name]
        if ((Test-Path -LiteralPath $dest) -and (FileHash $dest) -eq $f.sha256) {continue}
        $src=Join-Path $Folder $f.name
        if ((FileHash $src) -ne $f.sha256 -or (Get-Item -LiteralPath $src).Length -ne $f.size) {throw "Damaged file $($f.name)"}
        $pending+=$f
    }
    if (IsRunning) {throw 'Close Full Throttle before applying updates.'}
    $backup=Join-Path $Root ("F6Backups/"+(Get-Date -Format yyyyMMdd-HHmmss-fff))
    New-Item -ItemType Directory -Path $backup -Force | Out-Null
    $done=@()
    try {
        foreach ($f in $pending) {
            $dest=Join-Path $Root $Paths[$f.name]
            if (Test-Path -LiteralPath $dest) { Copy-Item -LiteralPath $dest -Destination "$backup/$($f.name)" }
            if (IsRunning) {throw 'Game reopened during update.'}
            $done+=$f.name
            Copy-Item -LiteralPath "$Folder/$($f.name)" -Destination $dest -Force
            if ((FileHash $dest) -ne $f.sha256) {throw "Write failed for $dest"}
        }
        if ((InstalledVersion $Root) -ne $Version) {throw 'Menu version mismatch.'}
        Write-Host "Installed v$Version. Backup saved in $backup"
    } catch {
        foreach ($n in $done) {
            $dest=Join-Path $Root $Paths[$n]
            if (Test-Path -LiteralPath "$backup/$n") {Copy-Item -LiteralPath "$backup/$n" -Destination $dest -Force}
            elseif (Test-Path -LiteralPath $dest) {Remove-Item -LiteralPath $dest}
        }
        throw
    }
}
