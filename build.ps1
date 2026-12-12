# Builds "BUKO Turbo.exe", fetches PresentMon (checksum pinned) and zips a release.
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
$bin=Join-Path $root 'bin'
New-Item -ItemType Directory -Path $bin -Force | Out-Null

$presentMon=Join-Path $bin 'PresentMon.exe'
$sha='809C339627136CB618B1C702A330045614D90BED42A9A4C74F0D817D8142845A'
if(-not (Test-Path -LiteralPath $presentMon)){
    Invoke-WebRequest -UseBasicParsing -OutFile $presentMon -Uri 'https://github.com/GameTechDev/PresentMon/releases/download/v2.6.1/PresentMon-2.6.1-x64.exe'
    Invoke-WebRequest -UseBasicParsing -OutFile (Join-Path $bin 'PresentMon-LICENSE.txt') -Uri 'https://raw.githubusercontent.com/GameTechDev/PresentMon/v2.6.1/LICENSE.txt'
}
if((Get-FileHash -LiteralPath $presentMon -Algorithm SHA256).Hash -ne $sha){throw 'PresentMon checksum mismatch'}

$csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $csc /nologo /target:winexe /optimize+ /r:System.Windows.Forms.dll "/win32icon:$root\assets\buko.ico" "/out:$root\BUKO Turbo.exe" "$root\src\Launcher.cs"
if($LASTEXITCODE){throw 'Launcher build failed'}

$zip=Join-Path $root 'BUKO-Turbo.zip'
Remove-Item -LiteralPath $zip -ErrorAction SilentlyContinue
$items='BUKO Turbo.exe','app','lang','bin','assets\buko.ico','LICENSE','README.md','README.tr.md'
$stage=Join-Path ([IO.Path]::GetTempPath()) "buko-stage-$PID"
foreach($i in $items){
    $target=Join-Path $stage $i
    New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $root $i) -Destination $target -Recurse
}
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
Remove-Item -LiteralPath $stage -Recurse -Force
# Installer (Inno Setup 6)
$iscc=@("${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe","$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe") | Where-Object {Test-Path -LiteralPath $_} | Select-Object -First 1
if(-not $iscc){throw 'Inno Setup 6 not found (winget install JRSoftware.InnoSetup)'}
$version=(Get-Content -LiteralPath (Join-Path $root 'app\version.txt') -Raw).Trim()
if((Get-Content -LiteralPath (Join-Path $root 'src\Launcher.cs') -Raw) -notmatch [regex]::Escape("$version.0")){throw "src\Launcher.cs version differs from $version"}
& $iscc /Qp "/DVersion=$version" (Join-Path $root 'installer\buko.iss')
if($LASTEXITCODE){throw 'Installer build failed'}
$setup=Join-Path $root 'BUKO-Turbo-Setup.exe'
$sums=foreach($f in $setup,$zip){"$((Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash.ToLower())  $(Split-Path $f -Leaf)"}
$sums | Set-Content -LiteralPath (Join-Path $root 'SHA256.txt') -Encoding ASCII
Write-Host "Built $zip"
