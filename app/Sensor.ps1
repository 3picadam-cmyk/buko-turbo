param([string]$OutFile,[int]$ParentPid,[int]$TargetPid,[switch]$Task)
# -Task: started by the scheduled task the installer created; no arguments come from outside.
if($Task){
    $taskDir=Join-Path $env:LOCALAPPDATA 'BukoTurbo'
    $OutFile=Join-Path $taskDir 'fps.txt'
    $ParentPid=[int](Get-Content -LiteralPath (Join-Path $taskDir 'app.pid') -Raw)
}
# Runs elevated. Two jobs: write FPS of the foreground app to a one-line file, and run the two
# fixed admin steps (Stop / Start) on request, so no permission prompt pops up over a game.
# Exits when the main app closes or the stop file appears.
$ErrorActionPreference='Stop'
$stop="$OutFile.stop"
$stateDir=Split-Path $OutFile
$request=Join-Path $stateDir 'admin-request.txt'
$answer=Join-Path $stateDir 'admin-answer.txt'
$alive=Join-Path $stateDir 'helper-alive.txt'
try{
    Add-Type -Path (Join-Path $PSScriptRoot 'PresentReader.cs')
    Add-Type -Namespace Buko -Name Win -MemberDefinition @'
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr window, out uint pid);
'@
    Remove-Item -LiteralPath $stop,$request,$answer -ErrorAction SilentlyContinue
    [BukoFps]::Start((Join-Path (Split-Path $PSScriptRoot) 'bin\PresentMon.exe'))
    try{
        $tick=0
        while((Get-Process -Id $ParentPid -ErrorAction SilentlyContinue) -and -not (Test-Path -LiteralPath $stop)){
            Start-Sleep -Milliseconds 250
            if(Test-Path -LiteralPath $request){
                $flags=@((Get-Content -LiteralPath $request -Raw).Trim() -split '\s+')
                Remove-Item -LiteralPath $request
                $code=99
                if($flags[0] -eq 'Stop' -or $flags[0] -eq 'Start'){
                    $argList="-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $PSScriptRoot 'Yonetici.ps1')`" -Action $($flags[0]) -ServiceFile `"$(Join-Path $stateDir 'durdurulan-servisler.txt')`""
                    foreach($f in 'PurgeRam','NoServices','Gpu'){if($flags -contains "-$f"){$argList+=" -$f"}}
                    $code=(Start-Process powershell.exe -ArgumentList $argList -WindowStyle Hidden -Wait -PassThru).ExitCode
                }
                Set-Content -LiteralPath $answer -Value $code
            }
            if((++$tick % 4)){continue}
            Set-Content -LiteralPath $alive -Value $PID
            if([BukoFps]::Error()){throw [BukoFps]::Error()}
            $target=[uint32]$TargetPid
            if(-not $target){[void][Buko.Win]::GetWindowThreadProcessId([Buko.Win]::GetForegroundWindow(),[ref]$target)}
            $v=[BukoFps]::Read([int]$target)
            $line=if($v){[string]::Format([Globalization.CultureInfo]::InvariantCulture,'{0};{1:0.0};{2:0.0};{3:0.00};{4:0.0}',$target,$v[0],$v[1],$v[2],$v[3])}else{"$target;;;;"}
            try{[IO.File]::WriteAllText($OutFile,$line)}catch{}
        }
    }finally{[BukoFps]::Stop()}
}catch{
    try{[IO.File]::WriteAllText($OutFile,"HATA;$($_.Exception.Message)")}catch{}
}finally{Remove-Item -LiteralPath $stop,$alive -ErrorAction SilentlyContinue}
