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

# ---- PC analysis ----
function GpuList {
    @(Get-CimInstance Win32_VideoController | Where-Object {$_.PNPDeviceID -like 'PCI\*'} | ForEach-Object {
        $vendor=if($_.PNPDeviceID -match 'VEN_10DE'){'NVIDIA'}elseif($_.PNPDeviceID -match 'VEN_1002'){'AMD'}elseif($_.PNPDeviceID -match 'VEN_8086'){'Intel'}else{'?'}
        [pscustomobject]@{Vendor=$vendor;Name=$_.Name;Driver=$_.DriverVersion}
    })
}
# Returns recommended option values; prints what it found and what to do by hand.
function AnalyzePC {
    Say "`n--- $(T 'anHead') ---"
    $cpu=@(Get-CimInstance Win32_Processor)[0]
    $sticks=@(Get-CimInstance Win32_PhysicalMemory)
    $ramGB=[math]::Round(($sticks | Measure-Object Capacity -Sum).Sum/1GB)
    $gpus=GpuList
    $battery=Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
    $onBattery=$battery -and @($battery)[0].BatteryStatus -eq 1
    Say "Windows $(if($isWin11){'11'}else{'10'}) ($([Environment]::OSVersion.Version.Build))"
    Say "CPU: $($cpu.Name.Trim()) ($($cpu.NumberOfCores)C/$($cpu.NumberOfLogicalProcessors)T)"
    Say "RAM: $ramGB GB"
    foreach($g in $gpus){Say "GPU: $($g.Name) [$($g.Vendor)] $($g.Driver)"}
    $disk=$null
    try{$disk=(Get-Partition -DriveLetter $env:SystemDrive[0] -ErrorAction Stop | Get-Disk | Get-PhysicalDisk -ErrorAction Stop).MediaType}catch{}
    if($disk){Say "Disk ($env:SystemDrive): $disk"}
    $low=$false
    foreach($row in [BukoBoost]::Refresh()){
        $f=$row -split '\|';Say "$(T 'screenN'): $($f[1])x$($f[2]) @ $($f[3]) Hz (max $($f[4]))"
        if([int]$f[4] -gt [int]$f[3]){$low=$true}
    }
    Say "`n$(T 'anAdvice')"
    if($low){Say "- $(T 'advHz')"}
    if($battery){Say "- $(T 'advBattery')"}
    if($ramGB -lt 16){Say "- $(T 'advRam')"}
    $rated=@($sticks | ForEach-Object {if($_.PartNumber -match 'M\d[A-Z](\d{4})C'){[int]$Matches[1]}})
    $now=($sticks | Measure-Object ConfiguredClockSpeed -Minimum).Minimum
    if($rated.Count -and ($rated | Measure-Object -Minimum).Minimum -gt $now){Say "- $(T 'xmp' (($rated | Measure-Object -Minimum).Minimum))"}
    if($disk -eq 'HDD'){Say "- $(T 'advHdd')"}
    if((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -ErrorAction SilentlyContinue).HwSchMode -ne 2){Say "- $(T 'advHags')"}
    try{if((Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard).VirtualizationBasedSecurityStatus -eq 2){Say "- $(T 'vbs')"}}catch{}
    if($gpus.Vendor -contains 'NVIDIA'){Say "- $(T 'manual')"}
    if($gpus.Vendor -contains 'AMD'){Say "- $(T 'advAmd')"}
    $vendors=@($gpus.Vendor)
    $hasWsl=[bool](Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' -ErrorAction SilentlyContinue)
    return @{
        Apps=$true;Tweaks=$true;Services=($disk -ne 'HDD');Priority=$true;Throttle=$true;Extra=$true
        Power=(-not $onBattery);CpuBoost=(-not $onBattery);Refresh=(-not $onBattery)
        Ram=($ramGB -le 16);Wsl=$hasWsl;Gpu=$false
    }
}
$analysisFile=Join-Path $stateDir 'analysis.json'
function RunAnalysis {
    $recommended=AnalyzePC
    $recommended | ConvertTo-Json | Set-Content -LiteralPath $analysisFile -Encoding UTF8
    Say (T 'anApplied')
}
