# "My system": what is in this PC. Read-only, and without serial numbers, user or computer names,
# MAC or IP addresses, so the text can be shared as it is. Lines are "@I|group|label|value".
function Spec([string]$group,[string]$label,$value) {
    $text="$value".Trim()
    if($text){Say ('@I|{0}|{1}|{2}' -f $group,($label -replace '\|','/'),($text -replace '\|','/'))}
}
function SystemSpecs {
    Check {
        $os=Get-CimInstance Win32_OperatingSystem
        $release=(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').DisplayVersion
        Spec 'Windows' (T 'siEdition') $os.Caption
        Spec 'Windows' (T 'siVersion') "$release (build $($os.BuildNumber)) · $($os.OSArchitecture)"
        Spec 'Windows' (T 'siInstalled') $os.InstallDate.ToString('yyyy-MM-dd')
        $up=(Get-Date)-$os.LastBootUpTime
        Spec 'Windows' (T 'siUptime') (T 'siUpFor' ([int][math]::Floor($up.TotalDays)) $up.Hours $up.Minutes)
    }
    Check {
        $cpu=@(Get-CimInstance Win32_Processor)[0]
        Spec (T 'iCpu') (T 'siModel') $cpu.Name
        Spec (T 'iCpu') (T 'siCores') "$($cpu.NumberOfCores) / $($cpu.NumberOfLogicalProcessors)"
        Spec (T 'iCpu') (T 'siClock') "$([math]::Round($cpu.MaxClockSpeed/1000,2)) GHz"
        Spec (T 'iCpu') 'L3' "$([math]::Round($cpu.L3CacheSize/1024)) MB"
        Spec (T 'iCpu') 'Socket' $cpu.SocketDesignation
    }
    Check {
        # video memory: WMI stops at 4 GB, the driver's registry value does not
        $memory=@{}
        foreach($k in Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}' -ErrorAction SilentlyContinue){
            $p=Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction SilentlyContinue
            if($p.DriverDesc -and $p.'HardwareInformation.qwMemorySize'){$memory[$p.DriverDesc]=[math]::Round($p.'HardwareInformation.qwMemorySize'/1GB)}
        }
        foreach($g in GpuList){
            $v=@(Get-CimInstance Win32_VideoController | Where-Object {$_.Name -eq $g.Name})[0]
            Spec (T 'gpu') (T 'siModel') $g.Name
            if($memory[$g.Name]){Spec (T 'gpu') 'VRAM' "$($memory[$g.Name]) GB"}
            Spec (T 'gpu') (T 'siDriver') "$($g.Driver)$(if($v.DriverDate){' · '+$v.DriverDate.ToString('yyyy-MM-dd')})"
        }
    }
    Check {
        $sticks=@(Get-CimInstance Win32_PhysicalMemory)
        $slots=(Get-CimInstance Win32_PhysicalMemoryArray | Measure-Object MemoryDevices -Sum).Sum
        Spec 'RAM' (T 'siTotal') "$([math]::Round(($sticks | Measure-Object Capacity -Sum).Sum/1GB)) GB · $($sticks.Count)/$slots"
        $type=@{24='DDR3';26='DDR4';34='DDR5'}[[int]$sticks[0].SMBIOSMemoryType]
        if($type){Spec 'RAM' (T 'siType') $type}
        $n=0
        foreach($s in $sticks){$n++;Spec 'RAM' "#$n" "$([math]::Round($s.Capacity/1GB)) GB · $($s.ConfiguredClockSpeed) MHz · $("$($s.Manufacturer)".Trim()) $("$($s.PartNumber)".Trim())"}
    }
    Check {
        $board=Get-CimInstance Win32_BaseBoard;$bios=Get-CimInstance Win32_BIOS
        Spec (T 'siBoard') (T 'siModel') "$($board.Manufacturer) $($board.Product)"
        Spec (T 'siBoard') 'BIOS' "$($bios.SMBIOSBIOSVersion)$(if($bios.ReleaseDate){' · '+$bios.ReleaseDate.ToString('yyyy-MM-dd')})"
    }
    Check {
        $n=0
        foreach($row in [BukoBoost]::Refresh()){$f=$row -split '\|';$n++;Spec (T 'siScreens') "$(T 'screenN') $n" "$($f[1])x$($f[2]) · $($f[3]) Hz (max $($f[4]))"}
        foreach($m in Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID -ErrorAction SilentlyContinue){
            $name=-join ($m.UserFriendlyName | Where-Object {$_} | ForEach-Object {[char]$_})
            if($name){Spec (T 'siScreens') (T 'siModel') $name}
        }
    }
    Check {
        foreach($d in Get-PhysicalDisk -ErrorAction Stop){Spec (T 'siDisks') $d.FriendlyName "$($d.MediaType) · $($d.BusType) · $([math]::Round($d.Size/1GB)) GB · $($d.HealthStatus)"}
    }
    Check {
        foreach($d in Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3'){Spec (T 'siDisks') $d.DeviceID "$([math]::Round($d.FreeSpace/1GB)) GB $(T 'scFree') / $([math]::Round($d.Size/1GB)) GB"}
    }
    Check {
        foreach($a in Get-NetAdapter -Physical -ErrorAction Stop | Where-Object {$_.Status -eq 'Up'}){Spec (T 'scNet') $a.InterfaceDescription $a.LinkSpeed}
    }
    Check {
        foreach($s in Get-CimInstance Win32_SoundDevice | Where-Object {$_.Status -eq 'OK'} | Select-Object -ExpandProperty Name -Unique){Spec (T 'siSound') ([string][char]0x266A) $s}
    }
    Say '@IEND'
}
