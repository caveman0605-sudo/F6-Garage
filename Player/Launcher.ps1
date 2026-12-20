param([switch]$Install,[switch]$Restore)
. "$PSScriptRoot/Common.ps1"
Add-Type -AssemblyName System.Windows.Forms
$root=Split-Path $PSScriptRoot -Parent
$exe="$root/FullThrottle.exe"
$dir=Join-Path $root $ScriptsDir
$offer="$dir/F6.offer"
$accept="$dir/F6.accept"
function Ask($body,$buttons='YesNo') {
    [Windows.Forms.MessageBox]::Show($body,'F6 Garage',$buttons,'Information').ToString()
}
function ClearOffer {
    foreach ($p in $offer,$accept) {if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p}}
}
function Download($Name) {
    if (!$Paths.ContainsKey($Name) -and $Name -notin @('manifest.json','manifest.sig')) {throw 'Unexpected asset'}
    $url="https://github.com/$Repo/releases/download/v$next/$Name"
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile "$stage/$Name" -TimeoutSec 300
}
function UpdateNow {
    Download 'manifest.json'
    Download 'manifest.sig'
    $m=CheckManifest $stage $next
    $i=0
    foreach ($f in $m.files) {
        $i++
        $path=Join-Path $root $Paths[$f.name]
        if ((Test-Path -LiteralPath $path) -and (FileHash $path) -eq $f.sha256) {continue}
        Write-Progress -Activity "F6 Garage v$next" -Status $f.name -PercentComplete (100*$i/$m.files.Count)
        Download $f.name
    }
    Write-Progress -Activity 'F6 Garage' -Completed
    while (IsRunning) {Start-Sleep -Seconds 2}
    ApplyFiles $root $stage $next
}
try {
    if (!(Test-Path -LiteralPath $exe)) {throw 'Place the F6Garage folder beside FullThrottle.exe.'}
    if (IsRunning) {throw 'Close Full Throttle first.'}
    CheckGame $root
    if (!(Test-Path -LiteralPath "$root/FullThrottle/Binaries/Win64/ue4ss/UE4SS.dll")) {throw 'Install the compatible UE4SS runtime first. See README.md.'}
    New-Item -ItemType Directory -Force -Path $dir|Out-Null
    ClearOffer
    if ($Restore) {
        $backup=Get-ChildItem -LiteralPath "$root/F6Backups" -Directory | Where-Object {Test-Path -LiteralPath "$($_.FullName)/main.lua"} | Sort-Object Name -Descending | Select-Object -First 1
        if (!$backup) {throw 'No previous menu backup found.'}
        if ((Ask "Restore files from $($backup.FullName)?") -eq 'Yes') {
            foreach ($n in $Paths.Keys) {
                $from="$($backup.FullName)/$n"
                if(Test-Path -LiteralPath $from){Copy-Item -LiteralPath $from -Destination (Join-Path $root $Paths[$n]) -Force}
            }
        }
        exit 0
    }
    if ($Install) {
        $local=Get-Content -LiteralPath "$PSScriptRoot/manifest.json" -Raw | ConvertFrom-Json
        ApplyFiles $root $PSScriptRoot ([int]$local.version)
        exit 0
    }
    $installed=InstalledVersion $root
    if (!$installed) {throw 'Run Install first.'}
    $stage=Join-Path ([IO.Path]::GetTempPath()) ('F6Garage-'+[guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stage|Out-Null
    $next=0
    try {
        $release=Invoke-RestMethod "https://api.github.com/repos/$Repo/releases/latest" -TimeoutSec 7 -Headers @{'User-Agent'='F6-Garage'}
        if ($release.tag_name -cmatch '^v([1-9][0-9]{0,5})$') {$next=[int]$Matches[1]}
    } catch {Write-Host 'GitHub unavailable. Continuing offline.'}
    $later=$false
    if ($next -gt $installed) {
        $notes=[string]$release.body
        if ($notes.Length -gt 900) {$notes=$notes.Substring(0,900)}
        $answer=Ask ("F6 Garage v$installed to v$next"+[Environment]::NewLine+$notes+[Environment]::NewLine+"Yes - Update before launch. No - Ask in F6. Cancel - Skip this session.") 'YesNoCancel'
        if ($answer -eq 'Yes') {UpdateNow}
        if ($answer -eq 'No') {
            [IO.File]::WriteAllText($offer,[string]$next)
            $later=$true
        }
    }
    Start-Process -FilePath $exe -WorkingDirectory $root -WindowStyle Normal
    if ($later) {
        Write-Host 'Select the update row in F6 to install after exit. Leave this window open.'
        Start-Sleep -Seconds 8
        while (IsRunning) {Start-Sleep -Seconds 2}
        if ((Test-Path -LiteralPath $accept) -and [IO.File]::ReadAllText($accept) -eq [string]$next) {UpdateNow}
    }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    [void](Ask $_.Exception.Message 'OK')
    exit 1
} finally {
    if ($later) {ClearOffer}
    if ($stage) {
        foreach ($n in @($Paths.Keys)+@('manifest.json','manifest.sig')) {
            $tmp=Join-Path $stage $n
            if (Test-Path -LiteralPath $tmp) {Remove-Item -LiteralPath $tmp}
        }
    }
}
