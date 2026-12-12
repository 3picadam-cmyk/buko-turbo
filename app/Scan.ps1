# PC analysis. Every check is read-only. Results stream to the window as "@S|state|title|value|advice"
# lines and end with "@DONE|score"; the profile is saved so the program knows this PC.
$profileFile=Join-Path $stateDir 'pc-profile.json'
$script:warnings=0
function Found([string]$state,[string]$title,[string]$value,[string]$advice='') {
    if($state -eq 'warn'){$script:warnings++}
    Say ('@S|{0}|{1}|{2}|{3}' -f $state,$title,($value -replace '\|','/'),($advice -replace '\|','/'))
}
function Check([scriptblock]$block) { try{& $block}catch{} }

# Files in the user's temp folder older than a day. Links are never followed.
function TempFiles {
    $limit=(Get-Date).AddDays(-1)
    $folders=New-Object Collections.Generic.Stack[string];$folders.Push([IO.Path]::GetTempPath())
    while($folders.Count){
        $dir=New-Object IO.DirectoryInfo($folders.Pop())
        try{$entries=$dir.GetFileSystemInfos()}catch{continue}
        foreach($e in $entries){
            if($e.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
            if($e -is [IO.DirectoryInfo]){$folders.Push($e.FullName)}
            elseif($e.LastWriteTime -lt $limit){$e}
        }
    }
}
function TempSizeMB { [long]$sum=0;foreach($f in TempFiles){$sum+=$f.Length};[math]::Round($sum/1MB) }
function CleanTemp {
    Say (T 'tempStart')
    [long]$freed=0;$count=0
    foreach($f in @(TempFiles)){
        try{$size=$f.Length;$f.Delete();$freed+=$size;$count++}catch{}   # files in use stay
    }
    Say (T 'tempDone' $count ([math]::Round($freed/1MB)))
}

function DeepScan {
    $script:warnings=0
    $recommended=@{Apps=$true;Tweaks=$true;Services=$true;Priority=$true;Throttle=$true;Extra=$true;Power=$true;CpuBoost=$true;Refresh=$true;Ram=$false;Wsl=$false;Gpu=$false}
    $facts=@{}
    Check {
        $os=Get-CimInstance Win32_OperatingSystem
        $facts.Windows="$($os.Caption) ($($os.BuildNumber))"
        Found 'ok' 'Windows' $facts.Windows
    }
    Check {
        $cpu=@(Get-CimInstance Win32_Processor)[0]
        $facts.Cpu=$cpu.Name.Trim()
        Found 'ok' (T 'iCpu') "$($facts.Cpu) · $($cpu.NumberOfCores)C/$($cpu.NumberOfLogicalProcessors)T"
    }
    Check {
        $sticks=@(Get-CimInstance Win32_PhysicalMemory)
        $gb=[math]::Round(($sticks | Measure-Object Capacity -Sum).Sum/1GB)
        $now=($sticks | Measure-Object ConfiguredClockSpeed -Minimum).Minimum
        $rated=@($sticks | ForEach-Object {if($_.PartNumber -match 'M\d[A-Z](\d{4})C'){[int]$Matches[1]}})
        $facts.RamGB=$gb;$recommended.Ram=$gb -le 16
        $advice='';$state='ok'
        if($rated.Count -and ($rated | Measure-Object -Minimum).Minimum -gt $now){$state='warn';$advice=T 'xmp' (($rated | Measure-Object -Minimum).Minimum)}
        if($gb -lt 16){$state='warn';$advice=T 'advRam'}
        Found $state 'RAM' "$gb GB · $now MHz · $($sticks.Count)x" $advice
    }
    Check {
        foreach($g in GpuList){
            $v=@(Get-CimInstance Win32_VideoController | Where-Object {$_.Name -eq $g.Name})[0]
            $old=$v.DriverDate -and ((Get-Date)-$v.DriverDate).TotalDays -gt 365
            $advice=$(if($old){T 'advDriver'}elseif($g.Vendor -eq 'AMD'){T 'advAmd'}elseif($g.Vendor -eq 'NVIDIA'){T 'manual'}else{''})
            $facts.Gpu="$($g.Name)"
            Found $(if($old){'warn'}else{'ok'}) (T 'gpu') "$($g.Name) · $($g.Driver)$(if($v.DriverDate){' · '+$v.DriverDate.ToString('yyyy-MM')})" $advice
        }
    }
    Check {
        $n=0
        foreach($row in [BukoBoost]::Refresh()){
            $f=$row -split '\|';$n++
            $low=[int]$f[4] -gt [int]$f[3]
            Found $(if($low){'warn'}else{'ok'}) "$(T 'screenN') $n" "$($f[1])x$($f[2]) · $($f[3]) Hz (max $($f[4]))" $(if($low){T 'advHz'}else{''})
        }
    }
    Check {
        $type=(Get-Partition -DriveLetter $env:SystemDrive[0] -ErrorAction Stop | Get-Disk | Get-PhysicalDisk -ErrorAction Stop).MediaType
        if($type -eq 'HDD'){$recommended.Services=$false}
        $d=Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
        $free=[math]::Round($d.FreeSpace/1GB);$full=($d.FreeSpace/$d.Size) -lt 0.12
        $advice=$(if($type -eq 'HDD'){T 'advHdd'}elseif($full){T 'advFull'}else{''})
        Found $(if($advice){'warn'}else{'ok'}) "Disk $env:SystemDrive" "$type · $free GB $(T 'scFree')" $advice
    }
    Check {
        $battery=@(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
        if($battery.Count){
            $onBattery=$battery[0].BatteryStatus -eq 1
            if($onBattery){$recommended.Power=$false;$recommended.CpuBoost=$false;$recommended.Refresh=$false}
            Found $(if($onBattery){'warn'}else{'info'}) (T 'scBattery') "$($battery[0].EstimatedChargeRemaining)%" (T 'advBattery')
        }
    }
    Check {
        $plan=(& powercfg.exe /getactivescheme | Out-String)
        if($plan -match '\((.+)\)'){Found 'info' (T 'scPlan') $Matches[1]}
    }
    Check {
        $hags=(Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -ErrorAction SilentlyContinue).HwSchMode -eq 2
        Found $(if($hags){'ok'}else{'warn'}) 'HAGS' (T $(if($hags){'oOn'}else{'oOff'})) $(if($hags){''}else{T 'advHags'})
    }
    Check {
        $vbs=(Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop).VirtualizationBasedSecurityStatus -eq 2
        Found $(if($vbs){'info'}else{'ok'}) 'VBS' (T $(if($vbs){'oOn'}else{'oOff'})) $(if($vbs){T 'vbs'}else{''})
    }
    Check {
        $mode=(Get-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -ErrorAction SilentlyContinue).AutoGameModeEnabled -ne 0
        Found $(if($mode){'ok'}else{'info'}) 'Game Mode' (T $(if($mode){'oOn'}else{'oOff'}))
    }
    Check {
        $all=@(Get-Process)
        $top=@($all | Group-Object ProcessName | ForEach-Object {[pscustomobject]@{Name=$_.Name;MB=[math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum/1MB)}} | Sort-Object MB -Descending | Select-Object -First 3)
        $heavy=($top | Measure-Object MB -Sum).Sum -gt 3072
        Found $(if($heavy){'warn'}else{'ok'}) (T 'scBack') "$($all.Count) · $(@($top | ForEach-Object {"$($_.Name) $($_.MB) MB"}) -join ', ')" $(if($heavy){T 'advBack'}else{''})
    }
    Check {
        $startup=@(Get-CimInstance Win32_StartupCommand).Count
        Found $(if($startup -gt 12){'warn'}else{'ok'}) (T 'scStartup') "$startup" $(if($startup -gt 12){T 'advStartup'}else{''})
    }
    Check {
        $temp=TempSizeMB
        Found $(if($temp -gt 2048){'warn'}else{'ok'}) (T 'scTemp') "$temp MB" $(if($temp -gt 2048){T 'advTemp'}else{''})
    }
    Check {
        $net=@(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object {$_.Status -eq 'Up'})
        foreach($a in $net){
            $wifi=$a.PhysicalMediaType -match '802\.11'
            Found $(if($wifi){'warn'}else{'ok'}) (T 'scNet') "$($a.InterfaceDescription) · $($a.LinkSpeed)" $(if($wifi){T 'advWifi'}else{''})
        }
    }
    Check {
        $broken=@(Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode<>0 AND ConfigManagerErrorCode<>22')
        Found $(if($broken.Count){'warn'}else{'ok'}) (T 'scDevices') $(if($broken.Count){"$($broken.Count): $($broken[0].Name)"}else{'OK'}) $(if($broken.Count){T 'advDevices'}else{''})
    }
    Check {
        $launchers=@()
        if(Test-Path 'HKCU:\Software\Valve\Steam'){$launchers+='Steam'}
        if(Test-Path "$env:ProgramData\Epic"){$launchers+='Epic'}
        if(Test-Path "$env:ProgramData\Riot Games"){$launchers+='Riot'}
        if(Test-Path "$env:ProgramData\Battle.net"){$launchers+='Battle.net'}
        if($launchers.Count){$facts.Launchers=$launchers -join ', ';Found 'info' (T 'scLaunch') $facts.Launchers}
    }
    Check {
        $guards=@(Get-Service -Name vgc,EasyAntiCheat,EasyAntiCheat_EOS,BEService,FACEIT -ErrorAction SilentlyContinue | ForEach-Object Name)
        if($guards.Count){Found 'info' 'Anti-cheat' "$($guards -join ', ')" (T 'scGuard')}
    }
    Check { $recommended.Wsl=[bool](Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' -ErrorAction SilentlyContinue) }
    $score=[math]::Max(40,100-6*$script:warnings)
    @{Date=(Get-Date -Format s);Score=$score;Facts=$facts;Recommended=$recommended} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $profileFile -Encoding UTF8
    Say "@DONE|$score"
}

# The short look taken right before boosting.
function QuickScan {
    $script:warnings=0
    Check {
        $ram=[math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,1)
        Found 'ok' 'RAM' "$ram GB $(T 'scFree')"
    }
    Check {
        $session=(Get-Process -Id $PID).SessionId
        $names=@($closeNames)+@($extraNames)
        $open=@(Get-Process | Where-Object {$_.SessionId -eq $session -and $names -contains $_.ProcessName} | Group-Object ProcessName)
        Found $(if($open.Count){'info'}else{'ok'}) (T 'scBack') "$($open.Count) · $(@($open | Select-Object -First 6 | ForEach-Object Name) -join ', ')"
    }
    Check {
        foreach($g in GpuList){Found 'ok' (T 'gpu') $g.Name}
        $low=@([BukoBoost]::Refresh() | Where-Object {$f=$_ -split '\|';[int]$f[4] -gt [int]$f[3]}).Count
        Found $(if($low){'warn'}else{'ok'}) (T 'screenN') $(if($low){T 'advHz'}else{'OK'})
    }
    Say "@DONE|"
}
