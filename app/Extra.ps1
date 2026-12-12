# CPU boost plan, background throttling, refresh rate, GPU preference, screens and PC analysis.
# Every change is written down first so RestoreSession can undo it.
if(-not ('BukoBoost' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'Boost.cs')}
$cpuPlanFile=Join-Path $stateDir 'cpu-plan.txt'
$throttleFile=Join-Path $stateDir 'throttled.json'
$refreshFile=Join-Path $stateDir 'refresh.json'
$highPlan='8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'

# ---- CPU: a temporary copy of High performance with parking off and aggressive boost ----
function EnableCpuBoost {
    if(-not (Test-Path -LiteralPath $powerBackup)){Set-Content -LiteralPath $powerBackup -Value (GetActivePowerGuid) -Encoding ASCII}
    $guid=$null
    if(Test-Path -LiteralPath $cpuPlanFile){$guid=(Get-Content -LiteralPath $cpuPlanFile -Raw).Trim()}
    if(-not $guid){
        $out=(& powercfg.exe /duplicatescheme $highPlan 2>&1 | Out-String)
        $match=[regex]::Match($out,'[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}')
        if(-not $match.Success){throw (T 'powerFail')}
        $guid=$match.Value
        Set-Content -LiteralPath $cpuPlanFile -Value $guid -Encoding ASCII
        $null=& powercfg.exe /changename $guid 'BUKO Turbo' 2>&1
        # minimum processor state, minimum unparked cores, boost mode = aggressive
        foreach($s in @(@('PROCTHROTTLEMIN',100),@('CPMINCORES',100),@('PERFBOOSTMODE',2))){
            $null=& powercfg.exe /setacvalueindex $guid SUB_PROCESSOR $s[0] $s[1] 2>&1
        }
    }
    $null=& powercfg.exe /setactive $guid 2>&1
    if($LASTEXITCODE -ne 0){throw (T 'powerFail')}
    Say (T 'cpuOn')
}
function RemoveCpuPlan {
    if(-not (Test-Path -LiteralPath $cpuPlanFile)){return}
    $guid=(Get-Content -LiteralPath $cpuPlanFile -Raw).Trim()
    if($guid -match '^[0-9a-fA-F-]{36}$' -and $guid -ne $highPlan -and (GetActivePowerGuid) -ne $guid){
        $null=& powercfg.exe /delete $guid 2>&1
        Remove-Item -LiteralPath $cpuPlanFile
    }
}

# ---- Background processes into efficiency mode ----
$neverThrottle='^(explorer|dwm|audiodg|sihost|ctfmon|fontdrvhost|taskhostw|ShellExperienceHost|StartMenuExperienceHost|powershell|PresentMon|obs32|obs64|Streamlabs.*|Discord.*|TeamSpeak.*|ts3client.*|mumble|vgc|vgtray|EasyAntiCheat.*|BEService.*|RadeonSoftware|AMDRS.*|nv.*|NVIDIA.*|LGHUB.*|Razer.*|iCUE.*|SteelSeries.*|voicemeeter.*|SonicStudio.*|Nahimic.*|GameInput.*|.*Input.*)$'
function ThrottleBackground {
    $session=(Get-Process -Id $PID).SessionId
    $done=@()
    if(Test-Path -LiteralPath $throttleFile){$done=Get-Content -LiteralPath $throttleFile -Raw | ConvertFrom-Json}
    $list=New-Object Collections.Generic.List[object]
    foreach($d in @($done)){if($d){$list.Add($d)}}
    $count=0
    foreach($p in @(Get-Process | Where-Object {$_.SessionId -eq $session -and $_.Id -ne $PID -and $_.MainWindowHandle -eq 0})){
        if($p.ProcessName -match $neverThrottle -or $gameNames -contains $p.ProcessName -or $p.ProcessName -match $launcherNames){continue}
        $path=ProcPath $p
        if(-not $path -or $path -like "$env:WINDIR\*" -or (IsProtectedApp $p.ProcessName $path) -or (IsGamePath $p.ProcessName $path)){continue}
        if([BukoBoost]::Throttle($p.Id,$true)){$list.Add([pscustomobject]@{Id=$p.Id;Name=$p.ProcessName});$count++}
    }
    if($list.Count){ConvertTo-Json -InputObject $list.ToArray() | Set-Content -LiteralPath $throttleFile -Encoding UTF8}
    Say (T 'throttled' $count)
}
function RestoreThrottle {
    if(-not (Test-Path -LiteralPath $throttleFile)){return}
    $done=Get-Content -LiteralPath $throttleFile -Raw | ConvertFrom-Json
    foreach($d in @($done)){
        $p=Get-Process -Id $d.Id -ErrorAction SilentlyContinue
        if($p -and $p.ProcessName -eq $d.Name){[void][BukoBoost]::Throttle($p.Id,$false)}
    }
    Remove-Item -LiteralPath $throttleFile
}

# ---- Monitors running below their maximum refresh rate ----
function ApplyRefresh {
    $changed=@()
    if(Test-Path -LiteralPath $refreshFile){$changed=@((Get-Content -LiteralPath $refreshFile -Raw | ConvertFrom-Json) | ForEach-Object {$_})}
    foreach($row in [BukoBoost]::Refresh()){
        $f=$row -split '\|'
        if([int]$f[4] -le [int]$f[3]){continue}
        if(-not @($changed | Where-Object {$_.Device -eq $f[0]}).Count){
            $changed+=[pscustomobject]@{Device=$f[0];Hz=[int]$f[3]}
            ConvertTo-Json -InputObject @($changed) | Set-Content -LiteralPath $refreshFile -Encoding UTF8
        }
        if([BukoBoost]::SetRefresh($f[0],[int]$f[4])){Say (T 'hzUp' $f[3] $f[4])}
    }
}
function RestoreRefresh {
    if(-not (Test-Path -LiteralPath $refreshFile)){return}
    $changed=Get-Content -LiteralPath $refreshFile -Raw | ConvertFrom-Json
    foreach($c in @($changed)){[void][BukoBoost]::SetRefresh($c.Device,[int]$c.Hz)}
    Remove-Item -LiteralPath $refreshFile
}

# ---- Tell Windows to run a game on the fast GPU (NVIDIA, AMD and Intel). Takes effect next launch. ----
function PreferFastGpu([string]$exe) {
    if(-not $exe){return}
    $key='HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'
    if(-not (Test-Path -LiteralPath $key)){New-Item -Path $key -Force | Out-Null}
    $item=Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
    if($item -and $item.PSObject.Properties[$exe]){return}   # the user already chose
    $st=LoadState
    $st.Settings=@($st.Settings)+[pscustomobject]@{Key=$key;Name=$exe;Old=$null;Kind='String'};SaveState $st
    New-ItemProperty -LiteralPath $key -Name $exe -Value 'GpuPreference=2;' -PropertyType String -Force | Out-Null
    Say (T 'gpuPref' (Split-Path $exe -Leaf))
}

# ---- Screens off / on without boosting ----
function ScreensOff {
    $n=[GamePrepDisplays]::Disable($displayBackup,[uint32[]]@(MonitorsToDisable))
    Say (T 'screensOff' $n)
}
function ScreensOn {
    if(-not (Test-Path -LiteralPath $displayBackup)){return}
    [GamePrepDisplays]::Restore($displayBackup);Say (T 'screensBack')
}

# ---- Graphics adapters ----
function GpuList {
    @(Get-CimInstance Win32_VideoController | Where-Object {$_.PNPDeviceID -like 'PCI\*'} | ForEach-Object {
        $vendor=if($_.PNPDeviceID -match 'VEN_10DE'){'NVIDIA'}elseif($_.PNPDeviceID -match 'VEN_1002'){'AMD'}elseif($_.PNPDeviceID -match 'VEN_8086'){'Intel'}else{'?'}
        [pscustomobject]@{Vendor=$vendor;Name=$_.Name;Driver=$_.DriverVersion}
    })
}
