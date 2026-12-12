param([ValidateSet('Stop','Start')][string]$Action,[string]$ServiceFile,[switch]$PurgeRam,[switch]$NoServices,[switch]$Gpu)
# Yonetici izni gereken tek dosya: servisleri gecici durdurur / geri baslatir.
$ErrorActionPreference='Stop'
# Dosyaya disaridan baska ad yazilsa bile yalniz bu servislere dokunulur.
# WerSvc: hata raporu, MapsBroker: harita indirme, lfsvc: konum, PcaSvc: uyumluluk, WSAIFabricSvc: Windows 11 AI
$allowed=@('SysMain','WSearch','DiagTrack','wuauserv','BITS','DoSvc','WerSvc','MapsBroker','lfsvc','PcaSvc','WSAIFabricSvc')
$failed=0
$gpuFile=Join-Path (Split-Path $ServiceFile) 'gpu-onceki.txt'
if($Gpu -or ($Action -eq 'Start' -and (Test-Path -LiteralPath $gpuFile))){
    try{
        Add-Type -Path (Join-Path $PSScriptRoot 'GpuBoost.cs')
        if($Action -eq 'Stop'){[GamePrepGpu]::Apply($gpuFile)}else{[GamePrepGpu]::Restore($gpuFile)}
    }catch{
        $failed++
        Set-Content -LiteralPath (Join-Path (Split-Path $ServiceFile) 'gpu-hata.txt') -Value $_.Exception.Message
    }
}
# Two Windows scheduler hints (the same ones popular tweak tools set). Old values are saved first.
$regFile=Join-Path (Split-Path $ServiceFile) 'admin-registry.json'
$mm='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
$regList=@(
    @{Key=$mm;Name='SystemResponsiveness';Value=10},
    @{Key="$mm\Tasks\Games";Name='GPU Priority';Value=8},
    @{Key="$mm\Tasks\Games";Name='Priority';Value=6},
    @{Key='HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling';Name='PowerThrottlingOff';Value=1}
)
try{
    if($Action -eq 'Stop' -and -not $NoServices -and -not (Test-Path -LiteralPath $regFile)){
        $old=@(foreach($r in $regList){
            $i=Get-ItemProperty -LiteralPath $r.Key -Name $r.Name -ErrorAction SilentlyContinue
            [pscustomobject]@{Name=$r.Name;Old=$(if($i){$i.($r.Name)}else{$null})}
        })
        ConvertTo-Json -InputObject $old | Set-Content -LiteralPath $regFile -Encoding ASCII
        foreach($r in $regList){
            if(-not (Test-Path -LiteralPath $r.Key)){New-Item -Path $r.Key -Force | Out-Null}
            New-ItemProperty -LiteralPath $r.Key -Name $r.Name -Value $r.Value -PropertyType DWord -Force | Out-Null
        }
    }elseif($Action -eq 'Start' -and (Test-Path -LiteralPath $regFile)){
        # Keys and names come only from the fixed list above; the file supplies numbers.
        # No @() here: PowerShell 5.1 would wrap the whole JSON array as one item.
        $old=Get-Content -LiteralPath $regFile -Raw | ConvertFrom-Json
        foreach($r in $regList){
            $o=$old | Where-Object {$_.Name -eq $r.Name} | Select-Object -First 1
            if($o.Old -isnot [int]){Remove-ItemProperty -LiteralPath $r.Key -Name $r.Name -ErrorAction SilentlyContinue}
            else{New-ItemProperty -LiteralPath $r.Key -Name $r.Name -Value ([int]$o.Old) -PropertyType DWord -Force | Out-Null}
        }
        Remove-Item -LiteralPath $regFile
    }
}catch{$failed++}
if($Action -eq 'Stop'){
    $stopped=@()
    if(Test-Path -LiteralPath $ServiceFile){$stopped=@(Get-Content -LiteralPath $ServiceFile)}
    foreach($name in $(if(-not $NoServices){$allowed})){
        try{
            $s=Get-Service -Name $name -ErrorAction SilentlyContinue
            if(-not $s -or $s.Status -ne 'Running'){continue}
            # Once kaydet: yarida kesilse bile geri baslatilabilsin.
            $stopped=@($stopped+$name | Select-Object -Unique)
            Set-Content -LiteralPath $ServiceFile -Value $stopped -Encoding ASCII
            Stop-Service -Name $name -Force -WarningAction SilentlyContinue
        }catch{$failed++}
    }
    if($PurgeRam){
        Add-Type -Namespace Prep -Name Mem -MemberDefinition @'
[DllImport("ntdll.dll")] public static extern int RtlAdjustPrivilege(int privilege, bool enable, bool thread, out bool was);
[DllImport("ntdll.dll")] public static extern int NtSetSystemInformation(int infoClass, ref int info, int length);
'@
        $was=$false
        [void][Prep.Mem]::RtlAdjustPrivilege(13,$true,$false,[ref]$was)
        $command=4 # MemoryPurgeStandbyList
        if([Prep.Mem]::NtSetSystemInformation(80,[ref]$command,4) -ne 0){$failed++}
    }
}else{
    if(Test-Path -LiteralPath $ServiceFile){
        foreach($name in @(Get-Content -LiteralPath $ServiceFile)){
            if($allowed -notcontains $name){continue}
            try{Start-Service -Name $name -WarningAction SilentlyContinue}catch{$failed++}
        }
        Remove-Item -LiteralPath $ServiceFile
    }
}
exit $failed
