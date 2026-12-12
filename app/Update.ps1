# In-app updates from GitHub releases. The download is checked against the release's SHA256.txt.
$appVersion=(Get-Content -LiteralPath (Join-Path $PSScriptRoot 'version.txt') -Raw).Trim()
$releaseApi='https://api.github.com/repos/3picadam-cmyk/buko-turbo/releases/latest'
$releaseBase='https://github.com/3picadam-cmyk/buko-turbo/releases/download/'
$updateDir=Join-Path $stateDir 'update'
$readyFile=Join-Path $updateDir 'ready.json'
$resultFile=Join-Path $updateDir 'result.txt'

# setup = installed with the installer, zip = portable folder, none = source checkout (never overwritten)
function InstallKind {
    if(Test-Path -LiteralPath (Join-Path $appRoot '.git')){return 'none'}
    if(Test-Path -LiteralPath (Join-Path $appRoot 'unins000.exe')){return 'setup'}
    return 'zip'
}
# Release JSON -> what to download, or $null when there is nothing newer.
function Get-UpdateInfo($release,[string]$current,[string]$kind) {
    if(-not $release -or $release.draft -or $release.prerelease){return $null}
    if($release.tag_name -notmatch '^v(\d+\.\d+\.\d+)$'){return $null}
    $version=$Matches[1]
    if([version]$version -le [version]$current){return $null}
    $name=$(if($kind -eq 'zip'){'BUKO-Turbo.zip'}else{'BUKO-Turbo-Setup.exe'})
    $file=@($release.assets | Where-Object {$_.name -eq $name})[0]
    $sums=@($release.assets | Where-Object {$_.name -eq 'SHA256.txt'})[0]
    if(-not $file -or -not $sums){return $null}
    foreach($asset in $file,$sums){if(-not ([string]$asset.browser_download_url).StartsWith($releaseBase)){return $null}}
    return [pscustomobject]@{Version=$version;Name=$name;Url=$file.browser_download_url;SumsUrl=$sums.browser_download_url;Notes=[string]$release.body}
}
function Test-UpdateFile([string]$file,[string]$sums,[string]$name) {
    $line=@($sums -split "`n" | Where-Object {$_.Trim() -match "^[0-9a-fA-F]{64}\s+$([regex]::Escape($name))$"})
    if($line.Count -ne 1){return $false}
    return (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -eq ($line[0].Trim() -split '\s+')[0]
}
# Runs in the worker so the window keeps moving while it downloads.
function DownloadUpdate {
    $info=Get-Content -LiteralPath (Join-Path $updateDir 'wanted.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    Say (T 'upDownloading' $info.Version)
    [Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $file=Join-Path $updateDir $info.Name
    $web=New-Object Net.WebClient
    try{
        $web.Headers['User-Agent']='BukoTurbo'
        $web.DownloadFile($info.Url,$file)
        $web.Headers['User-Agent']='BukoTurbo'
        $sums=$web.DownloadString($info.SumsUrl)
    }finally{$web.Dispose()}
    if(-not (Test-UpdateFile $file $sums $info.Name)){
        Remove-Item -LiteralPath $file
        throw (T 'upBadFile')
    }
    [pscustomobject]@{Version=$info.Version;File=$file;Notes=$info.Notes} | ConvertTo-Json | Set-Content -LiteralPath $readyFile -Encoding UTF8
}
