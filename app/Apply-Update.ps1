param([int]$AppPid,[string]$File,[string]$Dir,[ValidateSet('setup','zip')][string]$Kind,[string]$Lang='en',[switch]$NoStart)
# Copied to the update folder and run from there, because it replaces the files in $Dir.
$ErrorActionPreference='Stop'
$result=Join-Path (Split-Path $File) 'result.txt'
try{
    if($AppPid){Wait-Process -Id $AppPid -Timeout 60 -ErrorAction SilentlyContinue}
    # the FPS helper closes on its own once the app is gone; wait until it lets go of the files
    foreach($i in 1..40){
        if(-not (Get-Process PresentMon -ErrorAction SilentlyContinue)){break}
        Start-Sleep -Milliseconds 500
    }
    Start-Sleep -Seconds 1
    if($Kind -eq 'setup'){
        # Same installer as a first install, without any wizard page. Windows asks for permission once.
        $p=Start-Process -FilePath $File -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',"/LANG=$Lang" -Verb RunAs -Wait -PassThru
        if($p.ExitCode){throw "setup exit $($p.ExitCode)"}
    }else{
        $stage=Join-Path (Split-Path $File) 'stage'
        if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}
        Expand-Archive -LiteralPath $File -DestinationPath $stage
        if(-not (Test-Path -LiteralPath (Join-Path $stage 'app\BukoTurbo.ps1'))){throw 'unexpected archive'}
        Get-ChildItem -LiteralPath $stage | Copy-Item -Destination $Dir -Recurse -Force
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
    Set-Content -LiteralPath $result -Value 'ok' -Encoding ASCII
}catch{Set-Content -LiteralPath $result -Value "fail $($_.Exception.Message)" -Encoding UTF8}
Remove-Item -LiteralPath $File -ErrorAction SilentlyContinue
if(-not $NoStart){Start-Process -FilePath (Join-Path $Dir 'BUKO Turbo.exe') -WorkingDirectory $Dir}
