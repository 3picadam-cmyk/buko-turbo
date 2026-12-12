# Oyun hazirlik motoru: kapatma, kaydetme ve geri yukleme.
$ErrorActionPreference='Stop'
if(-not $stateDir){$stateDir=Join-Path $env:LOCALAPPDATA 'BukoTurbo'}
# Settings and pending-restore data of older versions move along.
$oldStateDir=Join-Path $env:LOCALAPPDATA 'GTA-Oyun-Hazirlik'
if((Test-Path -LiteralPath $oldStateDir) -and -not (Test-Path -LiteralPath $stateDir)){try{Move-Item -LiteralPath $oldStateDir -Destination $stateDir}catch{$stateDir=$oldStateDir}}
New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
$log=Join-Path $stateDir ('oturum-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.log')
$displayBackup=Join-Path $stateDir 'ekran-duzeni.bin'
$powerBackup=Join-Path $stateDir 'onceki-guc-plani.txt'
$stateFile=Join-Path $stateDir 'durum.json'
$optionFile=Join-Path $stateDir 'secenekler.json'
$serviceFile=Join-Path $stateDir 'durdurulan-servisler.txt'
$gpuFile=Join-Path $stateDir 'gpu-onceki.txt'
$gpuError=Join-Path $stateDir 'gpu-hata.txt'
if(-not ('GamePrepDisplays' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'MonitorControl.cs')}
if(-not ('BukoBench' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'Olcum.cs')}
$measureFile=Join-Path $stateDir 'olcum.json'
$appRoot=Split-Path $PSScriptRoot
$langFile=Join-Path $stateDir 'language.txt'
$languages='tr','en','de','es','fr','ru'
$script:Lang=$null
if(Test-Path -LiteralPath $langFile){$script:Lang=(Get-Content -LiteralPath $langFile -Raw).Trim()}
$installed=Join-Path $appRoot 'default-language.txt'
if($languages -notcontains $script:Lang -and (Test-Path -LiteralPath $installed)){$script:Lang=(Get-Content -LiteralPath $installed -Raw).Trim()}
if($languages -notcontains $script:Lang){
    $culture=(Get-UICulture).TwoLetterISOLanguageName
    $script:Lang=$(if($languages -contains $culture){$culture}else{'en'})
}
$script:Text=Get-Content -LiteralPath (Join-Path $appRoot "lang\$($script:Lang).json") -Raw -Encoding UTF8 | ConvertFrom-Json
function SetLanguage([string]$code) {
    $script:Lang=$code
    $script:Text=Get-Content -LiteralPath (Join-Path $appRoot "lang\$code.json") -Raw -Encoding UTF8 | ConvertFrom-Json
}
function T([string]$key) { $value=$script:Text.$key; if($null -eq $value){return $key}; if($args.Count){return ($value -f $args)}; return $value }
if(-not ('BukoProc' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'Native.cs')}
# Turkish writes the percent sign first.
function Pct($v) { $n=[math]::Round([double]$v,1); if($script:Lang -eq 'tr'){"%$n"}else{"$n%"} }
function ProcPath($p) { [BukoProc]::Path($p.Id) }
$monitorFile=Join-Path $stateDir 'ekran-secimi.json'
$script:LogSink=$null
$script:Options=@{Monitor=$true;Power=$true;Apps=$true;AI=$true;Wsl=$true;Tweaks=$true;Services=$true;Ram=$false;Priority=$true;Gpu=$false;Extra=$true;Launchers=$false;AutoGame=$false;InGame=$false;CpuBoost=$true;Throttle=$true;Refresh=$true}
if(Test-Path -LiteralPath $optionFile){
    try{$o=Get-Content -LiteralPath $optionFile -Raw | ConvertFrom-Json
        foreach($k in @($script:Options.Keys)){if($null -ne $o.$k){$script:Options[$k]=[bool]$o.$k}}}catch{}
}
function SaveOptions { $script:Options | ConvertTo-Json | Set-Content -LiteralPath $optionFile -Encoding UTF8 }
# Only these optional desktop applications may be closed automatically.
# Unknown high-memory processes are reported, not killed.
$closeNames=@('brave','chrome','msedge','firefox','opera','Discord','DiscordSystemHelper',
 'RiotClientServices','RiotClientCrashHandler','MSPCManager','DSATray',
 'CCXProcess','AdobeIPCBroker','AdobeNotificationClient',
 'GameBar','GameBarFTServer','GameBarPresenceWriter',
 'Teams','ms-teams','Widgets','WidgetService','wallpaper32','wallpaper64',
 'EpicGamesLauncher','EpicWebHelper','Spotify','Telegram','WhatsApp',
 'Steam','steamwebhelper','steamerrorreporter','UbisoftConnect','upc','EADesktop','OneDrive')
function Say([string]$message) {
    Write-Host $message; Add-Content -LiteralPath $log -Value $message
    if($script:LogSink){& $script:LogSink $message}
}
function FreeGB { [math]::Round((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB,2) }
function GetActivePowerGuid {
    $output=(& powercfg.exe /getactivescheme 2>&1 | Out-String)
    if($LASTEXITCODE -ne 0){throw (T 'powerFail')}
    $match=[regex]::Match($output,'[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}')
    if(-not $match.Success){throw (T 'powerFail')}
    return $match.Value.ToLowerInvariant()
}
function EnableGamePower {
    $high='8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
    $active=GetActivePowerGuid
    if($active -eq $high){Say (T 'powerSame');return}
    if(-not (Test-Path -LiteralPath $powerBackup)){Set-Content -LiteralPath $powerBackup -Value $active -Encoding ASCII}
    $null=(& powercfg.exe /setactive $high 2>&1 | Out-String)
    if($LASTEXITCODE -ne 0 -or (GetActivePowerGuid) -ne $high){throw (T 'powerFail')}
    Say (T 'powerHigh')
}
function RestoreGamePower {
    if(-not (Test-Path -LiteralPath $powerBackup)){return}
    $saved=(Get-Content -LiteralPath $powerBackup -Raw).Trim()
    if($saved -notmatch '^[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$'){throw (T 'powerFail')}
    $null=(& powercfg.exe /setactive $saved 2>&1 | Out-String)
    if($LASTEXITCODE -ne 0 -or (GetActivePowerGuid) -ne $saved){throw (T 'powerFail')}
    Remove-Item -LiteralPath $powerBackup
    Say (T 'powerBack')
}
function GetSecurityWindows {
    # Only separate product frontends. Never terminate scanners, agents, tray services or drivers.
    $frontends='^(SecHealthUI|AvastUI|AVGUI|egui|mbam|Malwarebytes|McUICnt|NortonUI|Avira\.Security|bdagent)$'
    $session=(Get-Process -Id $PID).SessionId
    return @(Get-Process | Where-Object {
        $_.SessionId -eq $session -and $_.MainWindowHandle -ne 0 -and $_.ProcessName -match $frontends
    })
}
function CloseSecurityWindows {
    foreach($p in @(GetSecurityWindows)){
        try{if($p.CloseMainWindow()){Say (T 'closed' $p.ProcessName)}else{Say (T 'notClosed' $p.ProcessName)}}
        catch{Say (T 'notClosed' $p.ProcessName)}
    }
}
# Ek arka plan: telefon baglantisi, bulut esitleme, Xbox, Adobe (Windows 10 ve 11)
$extraNames=@('PhoneExperienceHost','CrossDeviceService','XboxPcApp','Cortana','GoogleDriveFS','Dropbox',
 'RadeonSoftware','Adobe Desktop Service','CCLibrary','CoreSync','AdobeCollabSync','acrotray','Skype')
$isWin11=[Environment]::OSVersion.Version.Build -ge 22000

# Windows 11: pencereli/cercevesiz DirectX 10-11 oyunlari icin gecikme iyilestirmesi (geri alinir)
function ApplyWin11 {
    if(-not $isWin11){return}
    $key='HKCU:\Software\Microsoft\DirectX\UserGpuPreferences';$name='DirectXUserGlobalSettings'
    $item=Get-ItemProperty -LiteralPath $key -Name $name -ErrorAction SilentlyContinue
    $old=$null;if($item){$old=[string]$item.$name}
    if($old -match 'SwapEffectUpgradeEnable=1;'){return}
    $st=LoadState
    if(-not @($st.Settings | Where-Object {$_.Name -eq $name}).Count){
        $st.Settings=@($st.Settings)+[pscustomobject]@{Key=$key;Name=$name;Old=$old;Kind='String'};SaveState $st
    }
    if(-not (Test-Path -LiteralPath $key)){New-Item -Path $key -Force | Out-Null}
    $new=([string]$old -replace 'SwapEffectUpgradeEnable=\d;','')+'SwapEffectUpgradeEnable=1;'
    New-ItemProperty -LiteralPath $key -Name $name -Value $new -PropertyType String -Force | Out-Null
    Say (T 'setting' (T 'tWin11'))
}

function CleanupPreview {
    Say "`n--- $(T 'previewHead') ---"
    Say (T 'freeRam' (FreeGB))
    $targets=$closeNames
    if($script:Options.Extra){$targets+=$extraNames}
    if(-not $script:Options.Launchers){$targets=@($targets | Where-Object {$_ -notmatch $launcherNames})}
    $groups=@(Get-Process | Where-Object {
        $targets -contains $_.ProcessName -or ($script:Options.AI -and $_.ProcessName -match '^(ChatGPT|codex.*|Claude|Cursor|Windsurf|Copilot|Kiro|Trae|OpenCode|ollama|ollama app|LM Studio|lms)$')
    } | Group-Object ProcessName | ForEach-Object {
        [pscustomobject]@{App=$_.Name;Count=$_.Count;RAM_MB=[math]::Round(($_.Group|Measure-Object WorkingSet64 -Sum).Sum/1MB)}
    } | Sort-Object RAM_MB -Descending)
    if($groups.Count){Say (($groups|Format-Table -AutoSize|Out-String).TrimEnd())}else{Say (T 'previewNone')}
    Say (T 'previewSafe')
}
function IsProtectedApp([string]$Name,[string]$Path) {
    # NVIDIA apps/overlays and security products must survive every cleanup route.
    $nameGuard='^(vgc|vgtray|vgk|EasyAntiCheat.*|EACLauncher|BEService.*|BEDaisy|FACEIT.*|faceit.*|PnkBstr.*|xigncode.*|nProtect.*|GameGuard.*|mhyprot.*|NVIDIA.*|nvcontainer|nvdisplay.*|nvbackend|nvsphelper.*|nvtray|nvcplui|NvProfileUpdater.*|nvSmartMaxapp|MsMpEng|NisSrv|SecurityHealth.*|SecHealthUI|MpDefenderCoreService|smartscreen|avast.*|asw.*|avp.*|avguard|avg.*|bdagent|bdservicehost|vsserv|ekrn|egui.*|mbam.*|MBAMService|MBAMWsc|Malwarebytes.*|McAfee.*|McUICnt|McShield|mfe.*|Norton.*|N360|nsWscSvc|ccSvcHst|WRSA|Sophos.*|Sentinel.*|CSFalcon.*|Cylance.*|360.*|QH.*)$'
    $pathGuard='\\(NVIDIA Corporation|NVIDIA|Windows Defender|Windows Defender Advanced Threat Protection|Microsoft Defender|Malwarebytes|AVAST Software|AVG|Bitdefender|ESET|Kaspersky Lab|Norton|McAfee|Sophos|SentinelOne|CrowdStrike|Cylance|Webroot|Avira|Emsisoft|COMODO|Trend Micro|WindowsApps\\Microsoft\.SecHealthUI[^\\]*)\\'
    return ($Name -match $nameGuard -or ($Path -and $Path -match $pathGuard))
}
function CloseAIApps {
    $ai=@(Get-CimInstance Win32_Process | Where-Object {
        $_.ExecutablePath -and (
            $_.ExecutablePath -match '\\WindowsApps\\OpenAI\.(Codex|ChatGPT)_' -or
            $_.ExecutablePath -match '\\AppData\\Local\\OpenAI\\Codex\\' -or
            $_.Name -match '^(ChatGPT|Claude|Cursor|Windsurf|Copilot|Kiro|Trae|OpenCode|ollama|ollama app|LM Studio|lms)\.exe$'
        )
    })
    foreach($p in $ai) {
        if($p.ProcessId -eq $PID){continue}
        try {
            $alive=Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue
            if(-not $alive){continue}
            Remember $alive
            if($alive.MainWindowHandle -ne 0){[void]$alive.CloseMainWindow();[void]$alive.WaitForExit(2000)}
            if(Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue){Stop-Process -Id $p.ProcessId -ErrorAction Stop}
            Say (T 'closed' $p.Name)
        } catch {
            if(Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue){Say (T 'notClosed' $p.Name)}
        }
    }
}
# Selection window: one row per program, with select all / none.
function NewPicker($items) {
    Add-Type -AssemblyName PresentationFramework
    [xml]$x=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="460" Height="540" Topmost="True" WindowStartupLocation="CenterScreen" Background="#08090F" FontFamily="Bahnschrift, Segoe UI">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Foreground" Value="#F2F3FF"/><Setter Property="Background" Value="#171927"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="#33365A" BorderThickness="1" CornerRadius="3" Padding="12,7">
          <ContentPresenter HorizontalAlignment="Center"/></Border>
        <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#FF2D6F"/></Trigger></ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <DockPanel Margin="12">
    <UniformGrid DockPanel.Dock="Top" Columns="2" Margin="0,0,0,8"><Button x:Name="All" Margin="0,0,4,0"/><Button x:Name="None" Margin="4,0,0,0"/></UniformGrid>
    <Button x:Name="Ok" DockPanel.Dock="Bottom" Background="#C4245A" FontWeight="Bold" Margin="0,10,0,0"/>
    <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel x:Name="List"/></ScrollViewer>
  </DockPanel>
</Window>
"@
    $w=[Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $x))
    $w.Title=(T 'pickTitle')
    $icon=Join-Path $appRoot 'assets\buko.ico'
    if(Test-Path -LiteralPath $icon){$w.Icon=[Windows.Media.Imaging.BitmapFrame]::Create([Uri]$icon)}
    $panel=$w.FindName('List')
    foreach($g in @($items | Group-Object Name | Sort-Object {($_.Group | Measure-Object RAM_MB -Sum).Sum} -Descending)){
        $ram=($g.Group | Measure-Object RAM_MB -Sum).Sum;$vram=($g.Group | Measure-Object VRAM_MB -Sum).Sum
        $c=New-Object Windows.Controls.CheckBox;$c.Foreground='White';$c.Margin='2,5';$c.FontSize=13;$c.Tag=@($g.Group)
        $c.Content="$($g.Name)$(if($g.Count -gt 1){" ($($g.Count))"})   RAM $ram MB   VRAM $vram MB"
        [void]$panel.Children.Add($c)
    }
    $ok=$w.FindName('Ok');$all=$w.FindName('All');$none=$w.FindName('None')
    $ok.Content=(T 'pickOk');$all.Content=(T 'pickAll');$none.Content=(T 'pickNone')
    $all.Add_Click({param($s,$e) foreach($c in [Windows.Window]::GetWindow($s).FindName('List').Children){$c.IsChecked=$true}})
    $none.Add_Click({param($s,$e) foreach($c in [Windows.Window]::GetWindow($s).FindName('List').Children){$c.IsChecked=$false}})
    $ok.Add_Click({param($s,$e) [Windows.Window]::GetWindow($s).DialogResult=$true})
    return @{Window=$w;Panel=$panel}
}
function PickApps($items) {
    $p=NewPicker $items
    if($p.Window.ShowDialog() -ne $true){return}
    $p.Panel.Children | Where-Object {$_.IsChecked} | ForEach-Object {$_.Tag}
}
function SelectHeavyApps {
    $protected='^(System|Idle|Registry|Memory Compression|Secure System|svchost|dwm|csrss|wininit|winlogon|services|lsass|smss|explorer|fontdrvhost|audiodg|spoolsv|MsMpEng|NisSrv|SecurityHealth.*|powershell|pwsh|cmd|conhost|WindowsTerminal|OpenConsole|larp.*|darner.*|victory.*|ReVIctory.*|foxhound.*|AmericasLauncher|game_scarlett_master|nvcontainer|NVDisplay.Container|NVIDIA.*|GameInput.*|XboxService)$'
    $servicePids=@{}
    try{
        Get-CimInstance Win32_Service -ErrorAction Stop | Where-Object {$_.ProcessId -gt 0} | ForEach-Object {$servicePids[[int]$_.ProcessId]=$true}
    }catch{Say (T 'failed' 'WMI' $_.Exception.Message);return}
    $gpu=@{}
    try{foreach($s in (Get-Counter '\GPU Process Memory(*)\Dedicated Usage' -ErrorAction Stop).CounterSamples){
        if($s.InstanceName -match '^pid_(\d+)_'){$idValue=[int]$Matches[1];if(-not $gpu.ContainsKey($idValue)){$gpu[$idValue]=0};$gpu[$idValue]+=$s.CookedValue}
    }}catch{}
    $session=(Get-Process -Id $PID).SessionId
    $candidates=@(Get-Process | Where-Object {
        $_.SessionId -eq $session -and $_.ProcessName -notmatch $protected -and $_.Id -ne $PID -and -not $servicePids.ContainsKey($_.Id)
    } | ForEach-Object {
        $p=$_;$path=ProcPath $p
        $vram=0;if($gpu.ContainsKey($p.Id)){$vram=$gpu[$p.Id]}
        if($path -and -not (IsProtectedApp $p.ProcessName $path) -and -not (IsGamePath $p.ProcessName $path) -and $p.ProcessName -notmatch $launcherNames -and $path -notlike "$env:WINDIR\*" -and
           $path -notmatch '\\WindowsApps\\Microsoft\.' -and
           ($p.WorkingSet64 -ge 150MB -or $vram -ge 100MB)) {
            [pscustomobject]@{ProcessId=$p.Id;Name=$p.ProcessName;Path=$path;RAM_MB=[math]::Round($p.WorkingSet64/1MB);VRAM_MB=[math]::Round($vram/1MB)}
        }
    } | Sort-Object RAM_MB -Descending)
    if(-not $candidates.Count){Say (T 'heavyNone');return}
    Say (T 'heavyWarn')
    $selected=@(PickApps $candidates)
    if(-not $selected.Count){return}
    foreach($item in $selected | Sort-Object ProcessId -Unique){
        try{
            $p=Get-Process -Id $item.ProcessId -ErrorAction SilentlyContinue
            if(-not $p){continue}
            if((ProcPath $p) -ne $item.Path){continue}
            if(IsProtectedApp $p.ProcessName $item.Path){Say (T 'kept' $p.ProcessName);continue}
            Remember $p
            if($p.MainWindowHandle -ne 0){[void]$p.CloseMainWindow();[void]$p.WaitForExit(2500)}
            if(Get-Process -Id $item.ProcessId -ErrorAction SilentlyContinue){Stop-Process -Id $item.ProcessId -ErrorAction Stop}
            Say (T 'closed' $item.Name)
        }catch{Say (T 'notClosed' $item.Name)}
    }
    Say (T 'freeRam' (FreeGB))
}
function UsageReport {
    Say (T 'freeRam' (FreeGB))
    $gpu=@{}
    try {
        $samples=(Get-Counter '\GPU Process Memory(*)\Dedicated Usage' -ErrorAction Stop).CounterSamples
        foreach($s in $samples) { if($s.InstanceName -match '^pid_(\d+)_') {
            $processIdValue=[int]$Matches[1]
            if(-not $gpu.ContainsKey($processIdValue)){$gpu[$processIdValue]=0.0}
            $gpu[$processIdValue]+=$s.CookedValue
        }}
    } catch {}
    $start=@{}; Get-Process | ForEach-Object {$start[$_.Id]=$_.CPU}
    Start-Sleep -Milliseconds 1000
    $cores=[Environment]::ProcessorCount
    $rows=Get-Process | ForEach-Object {
        $load=0.0
        if($start.ContainsKey($_.Id) -and $null -ne $_.CPU){$load=[math]::Max(0,($_.CPU-$start[$_.Id]))/$cores*100}
        [pscustomobject]@{App=$_.ProcessName; RAM=[double]$_.WorkingSet64; VRAM=$(if($gpu.ContainsKey($_.Id)){$gpu[$_.Id]}else{0}); CPU=$load}
    } | Group-Object App | ForEach-Object {
        [pscustomobject]@{App=$_.Name; RAM_MB=[math]::Round(($_.Group|Measure-Object RAM -Sum).Sum/1MB);
          VRAM_MB=$(if($gpu.Count){[math]::Round(($_.Group|Measure-Object VRAM -Sum).Sum/1MB)}else{$null});
          CPU_pct=[math]::Round(($_.Group|Measure-Object CPU -Sum).Sum,1)}
    }
    Say "`n$(T 'topRam')"
    Say (($rows|Sort-Object RAM_MB -Descending|Select-Object -First 12|Format-Table -AutoSize|Out-String).TrimEnd())
    Say "`n$(T 'topVram')"
    Say (($rows|Sort-Object VRAM_MB -Descending|Select-Object -First 8|Format-Table -AutoSize|Out-String).TrimEnd())
}
function Cleanup([switch]$InGame) {
    $targets=$closeNames
    if($script:Options.Extra){$targets+=$extraNames}
    # Oyun acikken launcher kapatmak oyunu da kapatabilir.
    if($InGame -or -not $script:Options.Launchers){$targets=@($targets | Where-Object {$_ -notmatch $launcherNames})}
    $targets=@($targets | Where-Object {$gameNames -notcontains $_})
    $before=FreeGB
    Say "`n$(T 'cleanStart' $before)"
    # Kapatmadan ONCE hepsini kaydet: ana surec kapaninca yardimcilar da kaybolabilir.
    foreach($p in @(Get-Process -Name $targets -ErrorAction SilentlyContinue)){Remember $p}
    foreach($name in $targets) {
        foreach($p in @(Get-Process -Name $name -ErrorAction SilentlyContinue)) {
            try {
                $path=ProcPath $p
                if((IsProtectedApp $p.ProcessName $path) -or (IsGamePath $p.ProcessName $path)){Say (T 'kept' $p.ProcessName);continue}
                # Ask app windows to exit first. If still running, close the explicitly listed app.
                if($p.MainWindowHandle -ne 0){[void]$p.CloseMainWindow(); [void]$p.WaitForExit(2500)}
                $alive=Get-Process -Id $p.Id -ErrorAction SilentlyContinue
                if($alive){Stop-Process -Id $p.Id -ErrorAction Stop}
                Say (T 'closed' $name)
            } catch {
                if(Get-Process -Id $p.Id -ErrorAction SilentlyContinue){Say (T 'notClosed' $name)}
            }
        }
    }
    foreach($p in @(Get-CimInstance Win32_Process -Filter "Name='node.exe'" | Where-Object {$_.ExecutablePath -like 'C:\Program Files\Adobe\Adobe Creative Cloud Experience\*'})) {
        try{Stop-Process -Id $p.ProcessId -ErrorAction Stop;Say (T 'closed' 'Adobe node')}catch{Say (T 'notClosed' 'Adobe node')}
    }
    CloseSecurityWindows
    if($script:Options.Wsl -and (Get-Process vmmem,vmmemWSL,wslhost -ErrorAction SilentlyContinue)) {
        RememberWsl
        Say (T 'wsl')
        & wsl.exe --shutdown 2>&1 | ForEach-Object {Say ([string]$_)}
    }
    if($script:Options.AI){CloseAIApps}
    Start-Sleep -Seconds 2
    $after=FreeGB
    Say (T 'cleanDone' $before $after)
    $remaining=@(Get-Process -Name $targets -ErrorAction SilentlyContinue | Select-Object -ExpandProperty ProcessName -Unique)
    if($remaining.Count){Say (T 'notClosed' ($remaining -join ', '))}
    return $true
}

# ---- Durum kaydi: arac kapatilip acilsa da geri alinabilir ----
function LoadState {
    $st=@{Apps=@();Settings=@();Wsl=@()}
    if(Test-Path -LiteralPath $stateFile){
        $j=Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
        $st.Apps=@($j.Apps | Where-Object {$_})
        $st.Settings=@($j.Settings | Where-Object {$_})
        $st.Wsl=@($j.Wsl | Where-Object {$_})
    }
    return $st
}
function SaveState($st) {
    if(-not ($st.Apps.Count -or $st.Settings.Count -or $st.Wsl.Count)){
        Remove-Item -LiteralPath $stateFile -ErrorAction SilentlyContinue;return}
    $tmp="$stateFile.tmp"
    ConvertTo-Json -InputObject $st -Depth 4 | Set-Content -LiteralPath $tmp -Encoding UTF8
    Move-Item -LiteralPath $tmp -Destination $stateFile -Force
}
function HasPendingRestore {
    (Test-Path -LiteralPath $stateFile) -or (Test-Path -LiteralPath $displayBackup) -or (Test-Path -LiteralPath $powerBackup) -or (Test-Path -LiteralPath $serviceFile) -or (Test-Path -LiteralPath $gpuFile) -or (Test-Path -LiteralPath (Join-Path $stateDir 'admin-registry.json')) -or (Test-Path -LiteralPath $throttleFile) -or (Test-Path -LiteralPath $refreshFile)
}

# Yalniz kullanicinin gozle gordugu uygulamalar geri acilir; yardimci surecler acilmaz.
$relaunchAlways='^(RadeonSoftware|GoogleDriveFS|Dropbox|Discord|Steam|wallpaper32|wallpaper64|OneDrive|Spotify|Telegram|WhatsApp|ms-teams|Teams|EpicGamesLauncher|ollama app|Claude|ChatGPT)$'
$relaunchWindowed='^(brave|chrome|msedge|firefox|opera|UbisoftConnect|upc|EADesktop|Cursor|Windsurf|Kiro|Trae|OpenCode|LM Studio|Code|Obsidian|IDMan)$'
function Remember($p) {
    try{
        $path=ProcPath $p
        if(-not $path){return}
        $name=$p.ProcessName
        if($name -notmatch $relaunchAlways -and -not ($p.MainWindowHandle -ne 0)){return}
        if($name -match '^(steamwebhelper|steamerrorreporter|EpicWebHelper|DiscordSystemHelper)$'){return}
        # claude.exe ayni zamanda komut satiri araci; yalniz masaustu uygulamasini geri ac.
        if($name -eq 'claude' -and $p.MainWindowHandle -eq 0){return}
        $st=LoadState
        if(@($st.Apps | Where-Object {$_.Name -eq $name}).Count){return}
        $st.Apps=@($st.Apps)+[pscustomobject]@{Name=$name;Path=$path}
        SaveState $st
    }catch{Say (T 'failed' $p.ProcessName $_.Exception.Message)}
}
function RememberWsl {
    try{
        $env:WSL_UTF8='1'
        $running=@(& wsl.exe --list --running --quiet 2>$null | ForEach-Object {($_ -replace "`0",'').Trim()} |
            Where-Object {$_ -and $_ -notmatch '\s' -and $_ -notlike 'docker-desktop*'})
        if($LASTEXITCODE -ne 0 -or -not $running.Count){return}
        $st=LoadState
        $st.Wsl=@(@($st.Wsl)+$running | Select-Object -Unique)
        SaveState $st
    }catch{}
}

# ---- Geri alinabilir Windows ayarlari (yalniz HKCU, yonetici gerekmez) ----
$tweakList=@(
    @{Key='HKCU:\Software\Microsoft\GameBar';Name='AutoGameModeEnabled';Value=1;Label='tGameMode'},
    @{Key='HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications';Name='GlobalUserDisabled';Value=1;Label='tBgApps'},
    @{Key='HKCU:\System\GameConfigStore';Name='GameDVR_Enabled';Value=0;Label='tDvr'},
    @{Key='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR';Name='AppCaptureEnabled';Value=0;Label='tCapture'},
    @{Key='HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications';Name='ToastEnabled';Value=0;Label='tToast'},
    @{Key='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize';Name='EnableTransparency';Value=0;Label='tGlass'}
)
function ApplyTweaks {
    foreach($t in $tweakList){
        try{
            $old=$null
            $item=Get-ItemProperty -LiteralPath $t.Key -Name $t.Name -ErrorAction SilentlyContinue
            if($item){$old=$item.($t.Name)}
            if($null -ne $old -and [int]$old -eq $t.Value){continue}
            $st=LoadState
            if(-not @($st.Settings | Where-Object {$_.Key -eq $t.Key -and $_.Name -eq $t.Name}).Count){
                $st.Settings=@($st.Settings)+[pscustomobject]@{Key=$t.Key;Name=$t.Name;Old=$old}
                SaveState $st
            }
            if(-not (Test-Path -LiteralPath $t.Key)){New-Item -Path $t.Key -Force | Out-Null}
            New-ItemProperty -LiteralPath $t.Key -Name $t.Name -Value $t.Value -PropertyType DWord -Force | Out-Null
            Say (T 'setting' (T $t.Label))
        }catch{Say (T 'settingFail' (T $t.Label))}
    }
}
function RestoreTweaks {
    $st=LoadState;$left=@()
    foreach($s in $st.Settings){
        try{
            if($null -eq $s.Old){Remove-ItemProperty -LiteralPath $s.Key -Name $s.Name -ErrorAction SilentlyContinue}
            elseif($s.Kind -eq 'String'){New-ItemProperty -LiteralPath $s.Key -Name $s.Name -Value ([string]$s.Old) -PropertyType String -Force | Out-Null}
            else{New-ItemProperty -LiteralPath $s.Key -Name $s.Name -Value ([int]$s.Old) -PropertyType DWord -Force | Out-Null}
        }catch{$left+=$s;Say (T 'settingFail' $s.Name)}
    }
    if($st.Settings.Count){Say (T 'settingsBack' ($st.Settings.Count - $left.Count) $st.Settings.Count)}
    $st.Settings=@($left);SaveState $st
}

function StartApp($app) {
    $path=$app.Path;$launchArgs=$null
    if($app.Name -match '^(chrome|brave|msedge)$'){$launchArgs='--restore-last-session'}
    if($path -match '\\WindowsApps\\([^\\_]+)_[^\\]*__([a-z0-9]+)\\'){
        # Magaza uygulamalari dosya yolundan degil, uygulama kimliginden acilir.
        $family="$($Matches[1])_$($Matches[2])"
        $entry=Get-StartApps | Where-Object {$_.AppID -like "$family!*"} | Select-Object -First 1
        if(-not $entry){throw (T 'openFail' $app.Name)}
        Start-Process explorer.exe "shell:AppsFolder\$($entry.AppID)";return
    }
    if(-not (Test-Path -LiteralPath $path)){
        # Kendini guncelleyen uygulamalar (Discord) surum klasoru degistirir.
        $parent=Split-Path (Split-Path $path)
        $found=Get-ChildItem -Path (Join-Path $parent "app-*\$($app.Name).exe") -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if(-not $found){throw (T 'openFail' $app.Name)}
        $path=$found.FullName
    }
    if($app.Name -match '^(Steam)$'){$launchArgs='-silent'}
    if($app.Name -eq 'OneDrive'){$launchArgs='/background'}
    if($launchArgs){Start-Process -FilePath $path -ArgumentList $launchArgs}else{Start-Process -FilePath $path}
}
function RestoreApps {
    $st=LoadState;$left=@()
    foreach($app in $st.Apps){
        try{
            if(Get-Process -Name $app.Name -ErrorAction SilentlyContinue | Where-Object {(ProcPath $_) -eq $app.Path -and $_.MainWindowHandle -ne 0}){Say (T 'already' $app.Name);continue}
            StartApp $app;Say (T 'opened' $app.Name)
        }catch{$left+=$app;Say (T 'openFail' $app.Name)}
        if($script:LogSink){& $script:LogSink $null}
    }
    foreach($d in $st.Wsl){
        Start-Process wsl.exe -ArgumentList @('-d',$d,'--exec','sleep','infinity') -WindowStyle Hidden
        Say (T 'opened' "WSL $d")
    }
    # Acilamayanlar bir kez bildirilir; sonsuza kadar bekletilmez.
    $st.Apps=@();$st.Wsl=@();SaveState $st
}

# ---- Admin step ----
$aliveFile=Join-Path $stateDir 'helper-alive.txt'
function HelperAlive {
    (Test-Path -LiteralPath $aliveFile) -and ((Get-Date)-(Get-Item -LiteralPath $aliveFile).LastWriteTime).TotalSeconds -lt 5
}
$helperTask='BukoTurboHelper'
# The task is used only when it points at this very copy of the program.
function TaskReady {
    try{$t=Get-ScheduledTask -TaskName $helperTask -ErrorAction Stop
        return [bool](@($t.Actions)[0].Arguments -like "*$(Join-Path $PSScriptRoot 'Sensor.ps1')*")}catch{return $false}
}
function StartHelperTask {
    Set-Content -LiteralPath (Join-Path $stateDir 'app.pid') -Value $PID
    Start-ScheduledTask -TaskName $helperTask -ErrorAction Stop
}
function RunAdmin([string]$action,[switch]$Purge) {
    $flags=@()
    if($Purge){$flags+='-PurgeRam'}
    if(-not $script:Options.Services){$flags+='-NoServices'}
    if($action -eq 'Stop' -and $script:Options.Gpu){$flags+='-Gpu'}
    Remove-Item -LiteralPath $gpuError -ErrorAction SilentlyContinue
    if(-not (HelperAlive) -and (TaskReady)){
        StartHelperTask
        foreach($i in 1..80){Start-Sleep -Milliseconds 250;if(HelperAlive){break}}
    }
    if(HelperAlive){
        $request=Join-Path $stateDir 'admin-request.txt';$answer=Join-Path $stateDir 'admin-answer.txt'
        Remove-Item -LiteralPath $answer -ErrorAction SilentlyContinue
        Set-Content -LiteralPath $request -Value ((@($action)+$flags) -join ' ')
        foreach($i in 1..360){
            Start-Sleep -Milliseconds 250
            if(Test-Path -LiteralPath $answer){Start-Sleep -Milliseconds 100;return [int](Get-Content -LiteralPath $answer -Raw)}
        }
        return 99
    }
    $argList="-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$(Join-Path $PSScriptRoot 'Yonetici.ps1')`" -Action $action -ServiceFile `"$serviceFile`" $($flags -join ' ')"
    $p=Start-Process powershell.exe -Verb RunAs -ArgumentList $argList -WindowStyle Hidden -Wait -PassThru
    return $p.ExitCode
}
function AdminPrepare {
    $code=RunAdmin 'Stop' -Purge:$script:Options.Ram
    $names=@(if(Test-Path -LiteralPath $serviceFile){Get-Content -LiteralPath $serviceFile})
    if($names.Count){Say (T 'svcStopped' ($names -join ', '))}else{Say (T 'svcNone')}
    if($script:Options.Ram){Say (T 'purged')}
    if($script:Options.Gpu){
        if(Test-Path -LiteralPath $gpuError){Say (T 'gpuFail' (Get-Content -LiteralPath $gpuError -Raw))}
        else{Say (T 'gpuOk' (GpuStatus))}
    }
    if($code){Say (T 'adminWarn')}
}
$registryBackup=Join-Path $stateDir 'admin-registry.json'
function AdminRestore {
    if(-not ((Test-Path -LiteralPath $serviceFile) -or (Test-Path -LiteralPath $gpuFile) -or (Test-Path -LiteralPath $registryBackup))){return}
    if(RunAdmin 'Start'){Say (T 'adminBackFail')}else{Say (T 'adminBack')}
}

function GpuStatus {
    if(-not ('GamePrepGpu' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'GpuBoost.cs')}
    [GamePrepGpu]::Describe()
}

# Oncelik oyun kapaninca kendiliginden sifirlanir; geri alinacak bir sey yok.
$gameNames=@('larp','darner','victory','ReVIctory','foxhound','game_scarlett_master','GTA5','GTA5_Enhanced','RDR2','FiveM_GTAProcess','cs2','VALORANT-Win64-Shipping','FortniteClient-Win64-Shipping','r5apex','RainbowSix','cod','League of Legends','RobloxPlayerBeta','Minecraft.Windows','PUBG','TslGame')
# Games with anti-cheat are left completely alone: no handle is opened, nothing is changed.
$antiCheatGames='^(cs2|csgo|VALORANT.*|League of Legends|LeagueClient.*|FortniteClient.*|r5apex.*|RainbowSix.*|cod.*|bf.*|FC2\d|TslGame|PUBG|RobloxPlayerBeta|GTA5.*|FiveM.*|RDR2|Rust|RustClient|EscapeFromTarkov|DeadByDaylight.*|destiny2|Overwatch|RocketLeague|Marvel.*|DeltaForce.*|GenshinImpact|StarRail|ZenlessZoneZero)$'
function HasAntiCheat([string]$path) {
    $dir=Split-Path $path
    foreach($level in 1..4){
        if(-not $dir -or $dir -match '\\(steamapps\\common|Epic Games|Riot Games|XboxGames|Games)$'){break}
        foreach($name in 'EasyAntiCheat','EasyAntiCheat_EOS','BattlEye','AntiCheat','anticheatexpert','GameGuard','XIGNCODE'){
            if(Test-Path -LiteralPath (Join-Path $dir $name)){return $true}
        }
        $dir=Split-Path $dir
    }
    return $false
}
function BoostGame {
    foreach($p in @(Get-Process | Where-Object {$gameNames -contains $_.ProcessName -or $_.MainWindowHandle -ne 0})){
        $path=ProcPath $p
        if($gameNames -notcontains $p.ProcessName -and -not (IsGamePath $p.ProcessName $path)){continue}
        if($path -and (HasPendingRestore)){PreferFastGpu $path}
        if($p.ProcessName -match $antiCheatGames -or ($path -and (HasAntiCheat $path))){continue}
        try{if($p.PriorityClass -eq 'Normal'){$p.PriorityClass='AboveNormal';Say (T 'gamePriority' $p.ProcessName)}}catch{}
    }
}

function FpsCheck {
    Say "`n--- $(T 'checkHead') ---"
    Say "Windows $(if($isWin11){'11'}else{'10'}) ($([Environment]::OSVersion.Version.Build))"
    try{$vbs=(Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard).VirtualizationBasedSecurityStatus
        if($vbs -eq 2){Say (T 'vbs')}}catch{}
    $ram=@(Get-CimInstance Win32_PhysicalMemory)
    $now=($ram | Measure-Object ConfiguredClockSpeed -Minimum).Minimum
    $rated=@($ram | ForEach-Object {if($_.PartNumber -match 'M\d[A-Z](\d{4})C'){[int]$Matches[1]}})
    Say (T 'ramNow' $ram.Count $now)
    if($rated.Count){$low=($rated | Measure-Object -Minimum).Minimum;if($low -gt $now){Say (T 'xmp' $low)}}
    try{
        if(((& nvidia-smi.exe -q 2>$null) -join "`n") -match 'BAR1 Memory Usage\s+Total\s+:\s+(\d+)'){Say $(if([int]$Matches[1] -gt 256){T 'rebarOn'}else{T 'rebarOff'})}
    }catch{}
    try{Say "GPU: $(GpuStatus)"}catch{}
    Say (T 'manual')
}

# Kayitli secim yoksa ana ekran disindaki hepsi kapanir.
function MonitorsToDisable {
    if(Test-Path -LiteralPath $monitorFile){
        try{$j=Get-Content -LiteralPath $monitorFile -Raw | ConvertFrom-Json;return @($j.Disable | Where-Object {$null -ne $_} | ForEach-Object {[uint32]$_})}catch{}
    }
    return @([GamePrepDisplays]::List() | ForEach-Object {$f=$_ -split '\|';if($f[5] -ne '1'){[uint32]$f[0]}})
}

# ---- Once / sonra olcumu ----
function MeasureSystem {
    $load=[BukoBench]::CpuLoad(1500)
    $m=[ordered]@{
        FreeRam=[math]::Round((FreeGB),1)
        Processes=@(Get-Process).Count
        CpuLoad=[math]::Round($load,1)
        CpuScore=[BukoBench]::CpuScore()
        GpuLoad=$null; Vram=$null
    }
    try{
        $line=@(& nvidia-smi.exe --query-gpu=utilization.gpu,memory.used --format=csv,noheader,nounits 2>$null)[0]
        $parts=$line -split ','
        $m.GpuLoad=[int]$parts[0].Trim();$m.Vram=[math]::Round([int]$parts[1].Trim()/1024,1)
    }catch{}
    return $m
}

$launcherNames='^(Steam|steamwebhelper|steamerrorreporter|EpicGamesLauncher|EpicWebHelper|UbisoftConnect|upc|EADesktop|RiotClient.*)$'
# Steam, Epic, Riot, Xbox, Rockstar, GOG vb. klasorundeki her program oyun sayilir.
function IsGamePath([string]$name,[string]$path) {
    if(-not $path){return $false}
    if($name -match '^(wallpaper32|wallpaper64|vrdashboard|vrmonitor|vrserver|vrcompositor|EpicGamesLauncher|EpicWebHelper|Launcher|LauncherPatcher|SocialClubHelper|RiotClient.*)$'){return $false}
    return ($path -match '\\(steamapps\\common|Epic Games|Riot Games|XboxGames|Rockstar Games|GOG Games|GOG Galaxy\\Games|Games)\\')
}
function GameRunning {
    if(Get-Process -Name $gameNames -ErrorAction SilentlyContinue){return $true}
    foreach($p in @(Get-Process | Where-Object {$_.MainWindowHandle -ne 0})){
        if(IsGamePath $p.ProcessName (ProcPath $p)){return $true}
    }
    return $false
}
function Step([string]$label,[scriptblock]$action) {
    try{& $action}catch{Say (T 'failed' $label $_.Exception.Message)}
}
function PrepareGameSession {
    $inGame=GameRunning
    $before=$null
    if(-not (HasPendingRestore) -and -not $inGame){Say (T 'measuring');try{$before=MeasureSystem}catch{}}
    Say (T 'start')
    if($inGame){Say (T 'inGame')}
    if($script:Options.Services -or $script:Options.Ram -or $script:Options.Gpu){
        # During a game only the already-running helper may do this; a prompt would tab you out.
        if($inGame -and -not (HelperAlive) -and -not (TaskReady)){Say (T 'inGameNoAdmin')}else{Step 'Admin' {AdminPrepare}}
    }
    if($script:Options.CpuBoost){Step 'CPU' {EnableCpuBoost}}elseif($script:Options.Power){Step 'Power' {EnableGamePower}}
    if($script:Options.Tweaks){Step 'Windows' {ApplyTweaks;ApplyWin11}}
    if($script:Options.Monitor -and -not $inGame){Step 'Monitor' {$n=[GamePrepDisplays]::Disable($displayBackup,[uint32[]]@(MonitorsToDisable));Say (T 'screensOff' $n)}}
    if($script:Options.Apps){Step 'Cleanup' {[void](Cleanup -InGame:$inGame)}}
    if($script:Options.Throttle){Step 'CPU' {ThrottleBackground}}
    if($script:Options.Refresh -and -not $inGame){Step 'Hz' {ApplyRefresh}}
    if($before){
        try{
            Say (T 'settling')
            Start-Sleep -Seconds 8
            [ordered]@{Time=(Get-Date -Format 'dd.MM.yyyy HH:mm');Before=$before;After=(MeasureSystem)} |
                ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $measureFile -Encoding UTF8
        }catch{}
    }
    Say (T 'done')
}
function RestoreSession {
    Say (T 'restoring')
    if(Test-Path -LiteralPath $displayBackup){Step 'Monitor' {[GamePrepDisplays]::Restore($displayBackup);Say (T 'screensBack')}}
    Step 'Hz' {RestoreRefresh}
    Step 'CPU' {RestoreThrottle}
    Step 'Power' {RestoreGamePower;RemoveCpuPlan}
    Step 'Windows' {RestoreTweaks}
    Step 'Admin' {AdminRestore}
    Step 'Apps' {RestoreApps}
    Say (T 'restored')
}

. (Join-Path $PSScriptRoot 'Extra.ps1')
. (Join-Path $PSScriptRoot 'Update.ps1')
. (Join-Path $PSScriptRoot 'Scan.ps1')
. (Join-Path $PSScriptRoot 'Specs.ps1')
