# Ekran ustu gosterge (sag ust), FPS sensoru, genel kisayollar ve tepsi simgesi.
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
if(-not ('BukoGauge' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'Gauge.cs')}
if(-not ('Buko.Native' -as [type])){Add-Type -Namespace Buko -Name Native -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool RegisterHotKey(System.IntPtr window, int id, uint modifiers, uint key);
[DllImport("user32.dll")] public static extern bool UnregisterHotKey(System.IntPtr window, int id);
[DllImport("user32.dll")] public static extern short GetAsyncKeyState(int key);
[DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern bool SetWindowPos(System.IntPtr window, System.IntPtr after, int x, int y, int cx, int cy, uint flags);
[DllImport("user32.dll")] public static extern int GetWindowLong(System.IntPtr window, int index);
[DllImport("user32.dll")] public static extern int SetWindowLong(System.IntPtr window, int index, int value);
'@}

$fpsFile=Join-Path $stateDir 'fps.txt'
$uiFile=Join-Path $stateDir 'arayuz.json'
$script:settings=@{Boost='F10';Restore='F11';Overlay='F12';ShowOverlay=$false;Screen=0;Corner='TR';Size=1;Alpha=92}
$itemNames='Name','Shown','Compare','Low','Frame','Cpu','Ram','Gpu','Temp','Vram','Clock','Power','Turbo','Ping'
$script:items=@{};foreach($i in $itemNames){$script:items[$i]=$i -ne 'Ping'}
try{if(Test-Path -LiteralPath $uiFile){
    $j=Get-Content -LiteralPath $uiFile -Raw | ConvertFrom-Json
    foreach($k in @($script:settings.Keys)){if($null -ne $j.$k){$script:settings[$k]=$j.$k}}
    foreach($i in $itemNames){if($null -ne $j.Items.$i){$script:items[$i]=[bool]$j.Items.$i}}
}}catch{}
function SaveSettings {
    $all=$script:settings.Clone();$all.Items=$script:items
    $all | ConvertTo-Json | Set-Content -LiteralPath $uiFile -Encoding UTF8
}

# ---- FPS sensoru (yonetici) ----
$script:sensorStarted=$false
function StartSensor {
    if($script:sensorStarted){return}
    Remove-Item -LiteralPath $fpsFile,"$fpsFile.stop" -ErrorAction SilentlyContinue
    $script:sensorError=$false
    try{
        if(TaskReady){StartHelperTask}
        else{Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$(Join-Path $PSScriptRoot 'Sensor.ps1')`" -OutFile `"$fpsFile`" -ParentPid $PID"}
        $script:sensorStarted=$true
    }catch{AddLog (T 'fpsDenied')}
}
function StopSensor {
    if($script:sensorStarted){Set-Content -LiteralPath "$fpsFile.stop" -Value '1';$script:sensorStarted=$false}
}
$script:fpsHistory=New-Object Collections.Generic.List[object]
function ReadFps {
    try{
        if(-not (Test-Path -LiteralPath $fpsFile)){return $null}
        if(((Get-Date)-(Get-Item -LiteralPath $fpsFile).LastWriteTime).TotalSeconds -gt 4){return $null}
        $p=[IO.File]::ReadAllText($fpsFile) -split ';'
        if($p[0] -eq 'HATA'){if(-not $script:sensorError){$script:sensorError=$true;AddLog (T 'fpsFailed' $p[1])};return $null}
        if(-not $p[1]){return $null}
        $inv=[Globalization.CultureInfo]::InvariantCulture
        return [pscustomobject]@{Pid=[int]$p[0];Fps=[double]::Parse($p[1],$inv);Low=[double]::Parse($p[2],$inv);Ms=[double]::Parse($p[3],$inv);Shown=$(if($p[4]){[double]::Parse($p[4],$inv)}else{0});Time=Get-Date}
    }catch{return $null}
}
# Son N saniyenin ortalamasi (ayni oyun icin)
function AverageFps([int]$seconds) {
    $from=(Get-Date).AddSeconds(-$seconds)
    $rows=@($script:fpsHistory | Where-Object {$_.Time -gt $from -and $_.Pid -ne $PID})
    if($rows.Count -lt 3){return $null}
    $main=($rows | Group-Object Pid | Sort-Object Count -Descending | Select-Object -First 1)
    return [pscustomobject]@{Pid=[int]$main.Name;Fps=[math]::Round(($main.Group | Measure-Object Fps -Average).Average,1)}
}

# ---- Gosterge penceresi ----
[xml]$overlayXaml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" ShowInTaskbar="False"
        ShowActivated="False" Focusable="False" SizeToContent="WidthAndHeight" FontFamily="Consolas">
  <Border x:Name="Panel" Background="#08090F" BorderBrush="#FF2D6F" BorderThickness="0,0,3,0" Padding="14,10">
    <StackPanel x:Name="Root">
      <StackPanel x:Name="Values">
        <TextBlock x:Name="OvGame" FontSize="11" Foreground="#FF7A9E" TextTrimming="CharacterEllipsis"/>
        <TextBlock x:Name="OvFps" FontSize="38" FontWeight="Bold" Foreground="#FF2D6F" Text="-- FPS"/>
        <TextBlock x:Name="OvShown" FontSize="14" FontWeight="Bold" Foreground="#2BF5C6"/>
        <TextBlock x:Name="OvCompare" FontSize="13" FontWeight="Bold" Foreground="#FFC23D" Margin="0,0,0,6"/>
        <TextBlock x:Name="OvText" FontSize="13" Foreground="#F2F3FF"/>
      </StackPanel>
      <TextBlock x:Name="OvToast" FontSize="13" FontWeight="Bold" Foreground="#FFC23D" TextWrapping="Wrap" Visibility="Collapsed" Margin="0,6,0,0"/>
    </StackPanel>
  </Border>
</Window>
"@
$overlay=[Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $overlayXaml))
$ov=@{};foreach($n in 'Panel','OvShown','Values','OvFps','OvText','OvToast','OvGame','OvCompare'){$ov[$n]=$overlay.FindName($n)}
$overlayHandle=(New-Object Windows.Interop.WindowInteropHelper($overlay)).EnsureHandle()
# Tiklamalar oyuna gecsin, odak calmasin, Alt-Tab'da gorunmesin.
$style=[Buko.Native]::GetWindowLong($overlayHandle,-20)
[void][Buko.Native]::SetWindowLong($overlayHandle,-20,$style -bor 0x20 -bor 0x80 -bor 0x80000 -bor 0x08000000)
$script:toastUntil=[datetime]::MinValue

# Secili ekranin (0 = oyunun oldugu ekran) sag ust kosesi; fiziksel piksel ile.
function PlaceOverlay {
    $screens=[Windows.Forms.Screen]::AllScreens
    $n=[int]$script:settings.Screen
    if($n -ge 1 -and $n -le $screens.Count){$screen=$screens[$n-1]}
    else{$screen=[Windows.Forms.Screen]::FromHandle([Buko.Native]::GetForegroundWindow())}
    $source=[Windows.PresentationSource]::FromVisual($overlay)
    $scale=$(if($source){$source.CompositionTarget.TransformToDevice.M11}else{1})
    $w=$overlay.ActualWidth*$scale;$h=$overlay.ActualHeight*$scale
    $corner=[string]$script:settings.Corner
    $x=[int]$(if($corner -like '*L'){$screen.Bounds.Left+12}else{$screen.Bounds.Right-$w-12})
    $y=[int]$(if($corner -like 'B*'){$screen.Bounds.Bottom-$h-12}else{$screen.Bounds.Top+12})
    # HWND_TOPMOST, without resizing or taking focus
    [void][Buko.Native]::SetWindowPos($overlayHandle,[IntPtr](-1),$x,$y,0,0,0x0011)
}
function ApplyOverlayStyle {
    $scale=@(0.8,1.0,1.3)[[math]::Max(0,[math]::Min(2,[int]$script:settings.Size))]
    $ov.Panel.LayoutTransform=New-Object Windows.Media.ScaleTransform($scale,$scale)
    $ov.Panel.Opacity=[int]$script:settings.Alpha/100.0
    if($overlay.IsVisible){$overlay.UpdateLayout();PlaceOverlay}
}
$overlay.Add_SizeChanged({PlaceOverlay})
function UpdateOverlayVisibility {
    $toast=(Get-Date) -lt $script:toastUntil
    $ov.OvToast.Visibility=$(if($toast){'Visible'}else{'Collapsed'})
    $ov.Values.Visibility=$(if($script:settings.ShowOverlay){'Visible'}else{'Collapsed'})
    if($script:settings.ShowOverlay -or $toast){
        if(-not $overlay.IsVisible){$overlay.Show();PlaceOverlay}
    }elseif($overlay.IsVisible){$overlay.Hide()}
}
function Toast([string]$text,[int]$seconds=5) {
    $ov.OvToast.Text=$text;$script:toastUntil=(Get-Date).AddSeconds($seconds);UpdateOverlayVisibility
}
# ---- Ac / kapa FPS karsilastirmasi: her oyun icin turbo kapali ve acik ortalamasi ----
$compareFile=Join-Path $stateDir 'fps-karsilastirma.json'
$script:compare=@{}
try{if(Test-Path -LiteralPath $compareFile){
    $j=Get-Content -LiteralPath $compareFile -Raw | ConvertFrom-Json
    foreach($g in $j.PSObject.Properties){
        $script:compare[$g.Name]=@{Off=New-Object Collections.Generic.List[double];On=New-Object Collections.Generic.List[double]}
        foreach($v in @($g.Value.Off)){if($v){$script:compare[$g.Name].Off.Add($v)}}
        foreach($v in @($g.Value.On)){if($v){$script:compare[$g.Name].On.Add($v)}}
    }
}}catch{}
$script:lastGame=$null;$script:turboState=$null;$script:settleUntil=[datetime]::MinValue;$script:unsaved=0
function SaveCompare {
    try{if($script:compare.Count){$script:compare | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $compareFile -Encoding UTF8}}catch{}
}
function GameName($sample,$gpu) {
    if(-not $sample -or $sample.Pid -eq $PID){return $null}
    $p=Get-Process -Id $sample.Pid -ErrorAction SilentlyContinue
    if(-not $p){return $null}
    if($p.ProcessName -match '^(dwm|explorer|powershell|PresentMon|chrome|brave|msedge|firefox|opera|Discord|claude|Code|Cursor|ShellExperienceHost|SearchApp|ApplicationFrameHost|wallpaper32|wallpaper64|steamwebhelper|obs64)$'){return $null}
    $path=ProcPath $p
    if($gameNames -contains $p.ProcessName -or (IsGamePath $p.ProcessName $path) -or ($gpu -and $gpu[0] -ge 40)){return $p.ProcessName}
    return $null
}
function Record([string]$game,[double]$fps) {
    $on=HasPendingRestore
    # Ac/kapa aninda 10 sn olcum alinmaz: gecis takilmasi ortalamayi bozmasin.
    if($null -ne $script:turboState -and $on -ne $script:turboState){$script:settleUntil=(Get-Date).AddSeconds(10)}
    $script:turboState=$on
    if((Get-Date) -lt $script:settleUntil -or $script:job){return}
    if(-not $script:compare[$game]){$script:compare[$game]=@{Off=New-Object Collections.Generic.List[double];On=New-Object Collections.Generic.List[double]}}
    if($on){$list=$script:compare[$game].On}else{$list=$script:compare[$game].Off}
    $list.Add($fps);while($list.Count -gt 180){$list.RemoveAt(0)}
    $script:unsaved++;if($script:unsaved -ge 15){$script:unsaved=0;SaveCompare}
}
# {Off; On; Delta%} - yeterli ornek yoksa o taraf $null
function Comparison([string]$game) {
    $r=@{Off=$null;On=$null;Delta=$null}
    $c=$script:compare[$game];if(-not $c){return $r}
    if($c.Off.Count -ge 5){$r.Off=[math]::Round(($c.Off | Measure-Object -Average).Average)}
    if($c.On.Count -ge 5){$r.On=[math]::Round(($c.On | Measure-Object -Average).Average)}
    if($r.Off -and $r.On){$r.Delta=[math]::Round(($r.On-$r.Off)*100.0/$r.Off,1)}
    return $r
}

function GpuRead {
    $n=[BukoGauge]::Gpu();if($n){return $n}
    $p=[BukoBoost]::Gpu();if(-not $p){return $null}
    $t=[BukoBoost]::Temperature()
    return [double[]]@($p[0],$(if($t -gt 0){$t}else{-1}),$p[1],-1,-1,-1)
}
# Network delay, asked only while the line is switched on.
$script:pinger=$null;$script:pingTask=$null;$script:pingMs=$null;$script:pingNext=Get-Date
function PingValue {
    if($script:pingTask -and $script:pingTask.IsCompleted){
        $script:pingMs=$(if(-not $script:pingTask.IsFaulted -and $script:pingTask.Result.Status -eq 'Success'){$script:pingTask.Result.RoundtripTime}else{$null})
        $script:pingTask=$null
    }
    if(-not $script:pingTask -and (Get-Date) -ge $script:pingNext){
        $script:pingNext=(Get-Date).AddSeconds(2)
        if(-not $script:pinger){$script:pinger=New-Object Net.NetworkInformation.Ping}
        try{$script:pingTask=$script:pinger.SendPingAsync('1.1.1.1',1500)}catch{}
    }
    return $script:pingMs
}
# One summary when a measured game closes (only while the FPS helper is running).
$script:session=$null
function TrackSession([string]$game,$f) {
    $s=$script:session
    if($game -and $f){
        if(-not $s -or $s.Id -ne $f.Pid){$s=$script:session=@{Id=$f.Pid;Game=$game;Sum=0.0;Low=0.0;Count=0;Start=Get-Date}}
        $s.Sum+=$f.Fps;$s.Low+=$f.Low;$s.Count++
    }elseif($s -and -not (Get-Process -Id $s.Id -ErrorAction SilentlyContinue)){
        $script:session=$null
        if($s.Count -ge 60 -and $script:appSet.Summary){
            $text=T 'sessionSum' $s.Game ([math]::Round($s.Sum/$s.Count)) ([math]::Round($s.Low/$s.Count)) ([int]((Get-Date)-$s.Start).TotalMinutes)
            AddLog $text;Notify 'BUKO Turbo' $text
        }
    }
}
# $cpu cagirandan gelir (saniyede bir kez olculur)
function TickOverlay([double]$cpu,$ram,$gpu) {
    $f=ReadFps
    $game=GameName $f $gpu
    if($f){$script:fpsHistory.Add($f);while($script:fpsHistory.Count -gt 120){$script:fpsHistory.RemoveAt(0)}}
    if($game){$script:lastGame=$game;Record $game $f.Fps}
    TrackSession $game $f
    UpdateOverlayVisibility
    if(-not ($script:settings.ShowOverlay -and $overlay.IsVisible)){return}
    $i=$script:items
    $ov.OvGame.Text="$(if($game){$game}else{T 'oWait'})   $(Get-Date -Format HH:mm)"
    $ov.OvGame.Visibility=$(if($i.Name){'Visible'}else{'Collapsed'})
    if($f){$ov.OvFps.Text="$([math]::Round($f.Fps)) FPS"}else{$ov.OvFps.Text='-- FPS'}
    # Frames on screen differ from frames the game presents when the driver generates frames (AFMF, Smooth Motion).
    $generated=$i.Shown -and $f -and $f.Shown -gt $f.Fps*1.2
    $ov.OvShown.Visibility=$(if($generated){'Visible'}else{'Collapsed'})
    if($generated){$ov.OvShown.Text="$(T 'oShown') $([math]::Round($f.Shown)) FPS"}
    $c=Comparison $script:lastGame
    $ov.OvCompare.Visibility=$(if($i.Compare){'Visible'}else{'Collapsed'})
    $ov.OvCompare.Text="$(T 'oOff') $(if($c.Off){$c.Off}else{'--'})  |  $(T 'oOn') $(if($c.On){$c.On}else{'--'})$(if($null -ne $c.Delta){"  ($(Pct $c.Delta))"})"
    $rows=@()
    if($f -and $i.Low){$rows+=,@((T 'oLow'),('{0:0} FPS' -f $f.Low))}
    if($f -and $i.Frame){$rows+=,@((T 'oFrame'),('{0:0.0} ms' -f $f.Ms))}
    if($i.Cpu){$rows+=,@((T 'cpu'),(Pct $cpu))}
    if($i.Ram){$rows+=,@('RAM',('{0:0.0}/{1:0} GB' -f $ram[0],$ram[1]))}
    if($gpu){
        if($i.Gpu){$rows+=,@('GPU',(Pct $gpu[0]))}
        if($i.Temp -and $gpu[1] -ge 0){$rows+=,@((T 'oTemp'),('{0:0} C' -f $gpu[1]))}
        if($i.Vram){$rows+=,@('VRAM',('{0:0.0} GB' -f $gpu[2]))}
        if($i.Clock -and $gpu[3] -ge 0){$rows+=,@((T 'oCore'),('{0:0} MHz' -f $gpu[3]));$rows+=,@((T 'oMem'),('{0:0} MHz' -f $gpu[4]))}
        if($i.Power -and $gpu[5] -ge 0){$rows+=,@((T 'oPower'),('{0:0} W' -f $gpu[5]))}
    }
    if($i.Ping){$ms=PingValue;$rows+=,@('Ping',$(if($null -ne $ms){"$ms ms"}else{'--'}))}
    if($i.Turbo){$rows+=,@('TURBO',$(if(HasPendingRestore){T 'oOn'}else{T 'oOff'}))}
    $ov.OvText.Text=@($rows | ForEach-Object {'{0,-13}{1}' -f $_[0],$_[1]}) -join "`n"
    $ov.OvText.Visibility=$(if($rows.Count){'Visible'}else{'Collapsed'})
    PlaceOverlay
}
function ToggleOverlay {
    $script:settings.ShowOverlay=-not $script:settings.ShowOverlay;SaveSettings
    if($script:settings.ShowOverlay){StartSensor}elseif(-not $script:Options.InGame){StopSensor}
    ApplyOverlayStyle
    UpdateOverlayVisibility
    MarkFooter
    if($ui.PanelOv.Visibility -eq 'Visible'){ShowOverlayPanel}
}

# ---- Genel kisayollar ----
function ParseKey([string]$text) {
    $parts=$text -split '\+'
    $mods=0x4000   # tus basili tutulunca tekrar etmesin
    foreach($p in $parts[0..($parts.Count-1)]){switch($p){'Alt'{$mods=$mods -bor 1}'Ctrl'{$mods=$mods -bor 2}'Shift'{$mods=$mods -bor 4}}}
    $key=[Windows.Input.KeyInterop]::VirtualKeyFromKey([Windows.Input.Key]$parts[-1])
    return @{Mods=[uint32]$mods;Key=[uint32]$key}
}
function RegisterKeys($handle) {
    $failed=@();$id=0
    $script:polled=@{}
    foreach($name in 'Boost','Restore','Overlay'){
        $id++
        [void][Buko.Native]::UnregisterHotKey($handle,$id)
        try{$k=ParseKey $script:settings[$name]
            if(-not [Buko.Native]::RegisterHotKey($handle,$id,$k.Mods,$k.Key)){
                # Windows F12'yi hata ayiklayiciya ayirir: tus durumu ayrica izlenir.
                if($script:settings[$name] -eq 'F12'){$script:polled[$id]=@{Key=123;Down=$false}}
                else{$failed+=$script:settings[$name]}
            }
        }catch{$failed+=$script:settings[$name]}
    }
    return $failed
}
# Basildigi an (bir kez) kimligi dondurur
function PollKeys {
    foreach($id in @($script:polled.Keys)){
        $down=([Buko.Native]::GetAsyncKeyState($script:polled[$id].Key) -band 0x8000) -ne 0
        if($down -and -not $script:polled[$id].Down){$id}
        $script:polled[$id].Down=$down
    }
}
function UnregisterKeys($handle) { $script:polled=@{};1..3 | ForEach-Object {[void][Buko.Native]::UnregisterHotKey($handle,$_)} }
