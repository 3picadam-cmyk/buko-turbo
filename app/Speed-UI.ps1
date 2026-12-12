# Internet speed test screen: animated gauge, live graph, verdict and history.
if(-not ('BukoSpeed' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'SpeedTest.cs')}
$speedFile=Join-Path $stateDir 'speed-history.json'
[xml]$speedXaml=@"
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      Background="#FC08090F" Visibility="Collapsed">
  <Grid Margin="30,22,30,22">
    <Grid.ColumnDefinitions><ColumnDefinition Width="400"/><ColumnDefinition Width="*"/><ColumnDefinition Width="300"/></Grid.ColumnDefinitions>
    <DockPanel>
      <TextBlock x:Name="SpTitle" DockPanel.Dock="Top" FontSize="22" FontWeight="Bold" Foreground="#FF5A36"/>
      <TextBlock x:Name="SpServer" DockPanel.Dock="Top" FontSize="12" Foreground="#8E92B2" Margin="0,2,0,0"/>
      <TextBlock x:Name="SpNote" DockPanel.Dock="Bottom" FontSize="11" Foreground="#8E92B2" TextWrapping="Wrap" Margin="0,10,20,0"/>
      <Button x:Name="SpStart" DockPanel.Dock="Bottom" Background="#C4245A" FontWeight="Bold" FontSize="18" Padding="0,10" Margin="50,0,70,0"/>
      <Grid Width="360" Height="360" HorizontalAlignment="Left">
        <Path x:Name="SpTrack" Stroke="#1D2032" StrokeThickness="22" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
        <Path x:Name="SpArc" StrokeThickness="22" StrokeStartLineCap="Round" StrokeEndLineCap="Round">
          <Path.Stroke><LinearGradientBrush StartPoint="0,1" EndPoint="1,0"><GradientStop x:Name="SpC1" Color="#FF2D6F" Offset="0"/><GradientStop x:Name="SpC2" Color="#FFC23D" Offset="1"/></LinearGradientBrush></Path.Stroke>
        </Path>
        <Canvas x:Name="SpMarks"/>
        <Canvas>
          <Polygon Points="176,180 180,62 184,180" Fill="#F2F3FF">
            <Polygon.RenderTransform><RotateTransform x:Name="SpNeedle" CenterX="180" CenterY="180" Angle="-135"/></Polygon.RenderTransform>
          </Polygon>
          <Ellipse Canvas.Left="170" Canvas.Top="170" Width="20" Height="20" Fill="#FF2D6F"/>
        </Canvas>
        <StackPanel VerticalAlignment="Bottom" HorizontalAlignment="Center" Margin="0,0,0,28">
          <TextBlock x:Name="SpValue" FontSize="46" FontWeight="Bold" Foreground="#F2F3FF" HorizontalAlignment="Center" Text="0"/>
          <TextBlock x:Name="SpUnit" FontSize="12" Foreground="#8E92B2" HorizontalAlignment="Center" Text="Mbps"/>
        </StackPanel>
      </Grid>
    </DockPanel>
    <DockPanel Grid.Column="1" Margin="10,0,18,0">
      <UniformGrid x:Name="SpCards" DockPanel.Dock="Top" Columns="3"/>
      <StackPanel DockPanel.Dock="Bottom">
        <TextBlock x:Name="SpGrade" FontSize="16" FontWeight="Bold" Foreground="#2BF5C6" TextWrapping="Wrap"/>
        <StackPanel x:Name="SpVerdict" Margin="0,6,0,0"/>
      </StackPanel>
      <Border Background="#11121C" CornerRadius="4" Margin="3,10,3,12" Padding="8">
        <Canvas x:Name="SpGraph" ClipToBounds="True">
          <Polyline x:Name="SpLineDown" Stroke="#FF2D6F" StrokeThickness="2.5"/>
          <Polyline x:Name="SpLineUp" Stroke="#2BF5C6" StrokeThickness="2.5"/>
        </Canvas>
      </Border>
    </DockPanel>
    <DockPanel Grid.Column="2">
      <TextBlock x:Name="SpHistHead" DockPanel.Dock="Top" FontWeight="Bold" Foreground="#FF7A9E" Margin="0,0,0,8"/>
      <StackPanel DockPanel.Dock="Bottom">
        <UniformGrid Columns="2" Margin="-2,8,-2,0"><Button x:Name="SpCopy" Margin="2"/><Button x:Name="SpClear" Margin="2"/></UniformGrid>
        <Button x:Name="SpBack" Margin="0,4,0,0"/>
      </StackPanel>
      <Canvas x:Name="SpBars" DockPanel.Dock="Top" Height="64" Margin="0,0,0,8" ClipToBounds="True"/>
      <ScrollViewer VerticalScrollBarVisibility="Hidden"><StackPanel x:Name="SpHistory"/></ScrollViewer>
    </DockPanel>
  </Grid>
</Grid>
"@
$speedView=[Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $speedXaml))
$sp=@{};foreach($n in 'SpTitle','SpServer','SpNote','SpStart','SpTrack','SpArc','SpMarks','SpNeedle','SpValue','SpUnit','SpCards','SpGrade','SpVerdict','SpGraph','SpLineDown','SpLineUp','SpHistHead','SpCopy','SpClear','SpBack','SpBars','SpHistory'){$sp[$n]=$speedView.FindName($n)}
foreach($n in 'SpStart','SpCopy','SpClear','SpBack'){$sp[$n].Style=$window.FindResource([Windows.Controls.Button])}
[void]$window.FindName('Root').Children.Add($speedView)

# ---- Gauge: uneven scale like a car speedometer, so slow lines still move the needle ----
$spScale=@(0,5,10,25,50,100,250,500,1000)
function GaugeAngle([double]$v) {
    $last=$spScale.Count-1
    if($v -ge $spScale[$last]){return 135}
    for($i=0;$i -lt $last;$i++){
        if($v -le $spScale[$i+1]){return -135+270/$last*($i+($v-$spScale[$i])/($spScale[$i+1]-$spScale[$i]))}
    }
}
function GaugePoint([double]$angle,[double]$r) {
    $a=($angle-90)*[math]::PI/180
    New-Object Windows.Point((180+$r*[math]::Cos($a)),(180+$r*[math]::Sin($a)))
}
function ArcGeometry([double]$to) {
    if($to -le -134.5){return $null}
    $fig=New-Object Windows.Media.PathFigure;$fig.StartPoint=GaugePoint -135 160
    $seg=New-Object Windows.Media.ArcSegment((GaugePoint $to 160),(New-Object Windows.Size(160,160)),0,(($to+135) -gt 180),'Clockwise',$true)
    $fig.Segments.Add($seg)
    $g=New-Object Windows.Media.PathGeometry;$g.Figures.Add($fig);$g
}
$sp.SpTrack.Data=ArcGeometry 135
for($i=0;$i -lt $spScale.Count;$i++){
    $p=GaugePoint (-135+270/($spScale.Count-1)*$i) 128
    $t=New-Object Windows.Controls.TextBlock;$t.Text="$($spScale[$i])";$t.FontSize=12;$t.Foreground=Brush '#8E92B2';$t.Width=40;$t.TextAlignment='Center'
    [Windows.Controls.Canvas]::SetLeft($t,$p.X-20);[Windows.Controls.Canvas]::SetTop($t,$p.Y-8)
    [void]$sp.SpMarks.Children.Add($t)
}

# ---- Result cards ----
$spCard=@{}
foreach($c in @(@('down','spDown','#FF2D6F'),@('up','spUp','#2BF5C6'),@('ping','spPing','#FFC23D'),@('jitter','spJitter','#F2F3FF'),@('loss','spLoss','#F2F3FF'),@('load','spLoad','#7C6BFF'))){
    $b=New-Object Windows.Controls.Border;$b.Background=Brush '#11121C';$b.CornerRadius=4;$b.Margin='3';$b.Padding='10,7';$b.BorderBrush=Brush $c[2];$b.BorderThickness='0,2,0,0'
    $s=New-Object Windows.Controls.StackPanel
    $h=New-Object Windows.Controls.TextBlock;$h.FontSize=11;$h.Foreground=Brush '#8E92B2';$h.TextTrimming='CharacterEllipsis'
    $v=New-Object Windows.Controls.TextBlock;$v.FontSize=24;$v.FontWeight='Bold';$v.Foreground=Brush $c[2];$v.Text='--'
    [void]$s.Children.Add($h);[void]$s.Children.Add($v);$b.Child=$s
    [void]$sp.SpCards.Children.Add($b);$spCard[$c[0]]=@{Head=$h;Value=$v;Key=$c[1]}
}

$script:speed=$null;$script:spResult=$null
$script:spDownPoints=New-Object Collections.Generic.List[double];$script:spUpPoints=New-Object Collections.Generic.List[double]

function Num([double]$v) { if($v -lt 0){'--'}elseif($v -lt 10){'{0:0.0}' -f $v}else{'{0:0}' -f $v} }
function SetCard([string]$name,[string]$text) { $spCard[$name].Value.Text=$text }
function SetGauge([double]$v,[string]$unit) {
    $angle=GaugeAngle $v
    $sp.SpArc.Data=ArcGeometry $angle
    $anim=New-Object Windows.Media.Animation.DoubleAnimation($angle,[Windows.Duration][TimeSpan]::FromMilliseconds(220))
    $sp.SpNeedle.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty,$anim)
    $sp.SpValue.Text=Num $v;$sp.SpUnit.Text=$unit
}
function GaugeColor([string]$a,[string]$b) {
    $sp.SpC1.Color=[Windows.Media.ColorConverter]::ConvertFromString($a);$sp.SpC2.Color=[Windows.Media.ColorConverter]::ConvertFromString($b)
}
$sp.SpC1=$speedView.FindName('SpC1');$sp.SpC2=$speedView.FindName('SpC2')

function DrawGraph {
    $w=$sp.SpGraph.ActualWidth;$h=$sp.SpGraph.ActualHeight
    if($w -le 0 -or $h -le 0){return}
    $max=10
    foreach($v in @($script:spDownPoints)+@($script:spUpPoints)){if($v -gt $max){$max=$v}}
    foreach($pair in @(@($script:spDownPoints,'SpLineDown'),@($script:spUpPoints,'SpLineUp'))){
        $points=New-Object Windows.Media.PointCollection
        for($i=0;$i -lt $pair[0].Count;$i++){$points.Add((New-Object Windows.Point(($w*$i/99),($h-$h*0.95*$pair[0][$i]/$max))))}
        $sp[$pair[1]].Points=$points
    }
}

# Grade for online play: how much the ping grows while the line is busy (bufferbloat).
function SpeedGrade($r) {
    if($r.Ping -lt 0){return '?'}
    $added=[math]::Max(0,[math]::Max($r.LoadDown,$r.LoadUp)-$r.Ping)
    $grade=if($added -lt 15){0}elseif($added -lt 40){1}elseif($added -lt 100){2}else{3}
    if($r.Loss -ge 5 -or $r.Ping -ge 90){$grade=3}elseif($r.Loss -gt 0 -or $r.Jitter -ge 15 -or $r.Ping -ge 50){$grade=[math]::Max($grade,2)}
    'ABCD'[$grade].ToString()
}
function ShowSpeedResult($r) {
    SetCard 'down' "$(Num $r.Down) Mbps";SetCard 'up' "$(Num $r.Up) Mbps"
    SetCard 'ping' $(if($r.Ping -ge 0){"$(Num $r.Ping) ms"}else{'--'})
    SetCard 'jitter' $(if($r.Ping -ge 0){"$(Num $r.Jitter) ms"}else{'--'})
    SetCard 'loss' $(if($r.Ping -ge 0){"$([math]::Round($r.Loss))%"}else{'--'})
    SetCard 'load' $(if($r.LoadDown -ge 0 -or $r.LoadUp -ge 0){"$(Num ([math]::Max($r.LoadDown,$r.LoadUp))) ms"}else{'--'})
    $grade=SpeedGrade $r
    $sp.SpGrade.Text=if($grade -eq '?'){''}else{"$(T 'spGrade'): $grade  -  $(T "spGrade$grade")"}
    $sp.SpGrade.Foreground=Brush @{A='#2BF5C6';B='#2BF5C6';C='#FFC23D';D='#FF2D6F';'?'='#8E92B2'}[$grade]
    $sp.SpVerdict.Children.Clear()
    foreach($line in @(@(($r.Down -ge 25),'spUse4k'),@(($r.Up -ge 8),'spUseLive'),@(($r.Up -ge 3),'spUseCall'),@(($r.Down -ge 100),'spUseGet'))){
        $t=New-Object Windows.Controls.TextBlock;$t.FontSize=12.5
        $t.Text="$(if($line[0]){[string][char]0x2713}else{[string][char]0x2717})  $(T $line[1])";$t.Foreground=Brush $(if($line[0]){'#D3D6F0'}else{'#FF7A9E'})
        [void]$sp.SpVerdict.Children.Add($t)
    }
    if($r.Down -gt 0){
        $t=New-Object Windows.Controls.TextBlock;$t.FontSize=12.5;$t.Foreground=Brush '#8E92B2';$t.Margin='0,3,0,0'
        $t.Text=T 'spTime' ([math]::Max(1,[math]::Round(50*8000/$r.Down/60)))
        [void]$sp.SpVerdict.Children.Add($t)
    }
}

# ---- History ----
function SpeedHistory {
    if(-not (Test-Path -LiteralPath $speedFile)){return}
    try{$list=Get-Content -LiteralPath $speedFile -Raw -Encoding UTF8 | ConvertFrom-Json;foreach($r in $list){$r}}catch{}
}
function SaveSpeed($r) {
    $all=@($r)+@(SpeedHistory) | Select-Object -First 100
    ConvertTo-Json -InputObject @($all) | Set-Content -LiteralPath $speedFile -Encoding UTF8
}
function ShowSpeedHistory($list) {
    $sp.SpHistory.Children.Clear();$sp.SpBars.Children.Clear()
    $list=@($list)
    if(-not $list.Count){
        $t=New-Object Windows.Controls.TextBlock;$t.Text=T 'spNoHist';$t.Foreground=Brush '#8E92B2';$t.TextWrapping='Wrap'
        [void]$sp.SpHistory.Children.Add($t);return
    }
    $max=[math]::Max(1,($list | Measure-Object Down -Maximum).Maximum)
    $recent=@($list | Select-Object -First 20);[array]::Reverse($recent)
    for($i=0;$i -lt $recent.Count;$i++){
        $bar=New-Object Windows.Shapes.Rectangle;$bar.Width=11;$bar.Height=[math]::Max(2,62*$recent[$i].Down/$max);$bar.Fill=Brush '#C4245A';$bar.RadiusX=2;$bar.RadiusY=2
        $bar.ToolTip="$($recent[$i].Date)  $(Num $recent[$i].Down) Mbps"
        [Windows.Controls.Canvas]::SetLeft($bar,$i*15);[Windows.Controls.Canvas]::SetBottom($bar,0)
        [void]$sp.SpBars.Children.Add($bar)
    }
    foreach($r in $list){
        $b=New-Object Windows.Controls.Border;$b.Background=Brush '#11121C';$b.CornerRadius=3;$b.Padding='8,5';$b.Margin='0,0,0,4';$b.Cursor='Hand';$b.Tag=$r
        $t=New-Object Windows.Controls.TextBlock;$t.FontSize=12;$t.Foreground=Brush '#D3D6F0'
        $head=New-Object Windows.Documents.Run("$($r.Date)   $($r.Grade)`r`n");$head.Foreground=Brush '#8E92B2';$head.FontSize=11
        $t.Inlines.Add($head)
        $t.Inlines.Add((New-Object Windows.Documents.Run("$([char]0x2193) $(Num $r.Down)   $([char]0x2191) $(Num $r.Up) Mbps   $(if($r.Ping -ge 0){"$(Num $r.Ping) ms"})")))
        $b.Child=$t
        $b.Add_MouseLeftButtonUp({param($s,$e) if(-not $script:speed){$script:spResult=$s.Tag;ShowSpeedResult $s.Tag;SetGauge $s.Tag.Down 'Mbps'}})
        [void]$sp.SpHistory.Children.Add($b)
    }
}

# ---- Run ----
$spTimer=New-Object Windows.Threading.DispatcherTimer
$spTimer.Interval=[TimeSpan]::FromMilliseconds(100)
function EndSpeed {
    $spTimer.Stop();$script:speed=$null
    $sp.SpStart.Content=T 'spStart'
}
$spTimer.Add_Tick({
    $s=$script:speed;if(-not $s){return}
    if($s.Server){$sp.SpServer.Text=$s.Server}
    if($s.Ping -ge 0){SetCard 'ping' "$(Num $s.Ping) ms";SetCard 'jitter' "$(Num $s.Jitter) ms";SetCard 'loss' "$([math]::Round($s.Loss))%"}
    switch($s.Phase){
        'ping' {$sp.SpGrade.Text="$(T 'spPinging')  $([math]::Round($s.Progress*100))%"}
        'down' {
            GaugeColor '#FF2D6F' '#FFC23D';SetGauge $s.Mbps "$(T 'spDown')  Mbps"
            SetCard 'down' "$(Num $s.Mbps) Mbps";$sp.SpGrade.Text="$(T 'spDowning')  $([math]::Round($s.Progress*100))%"
            if($script:spDownPoints.Count -lt 100){$script:spDownPoints.Add($s.Mbps)};DrawGraph
        }
        'up' {
            GaugeColor '#2BF5C6' '#7C6BFF';SetGauge $s.Mbps "$(T 'spUp')  Mbps"
            SetCard 'down' "$(Num $s.Down) Mbps";SetCard 'up' "$(Num $s.Mbps) Mbps";$sp.SpGrade.Text="$(T 'spUping')  $([math]::Round($s.Progress*100))%"
            if($script:spUpPoints.Count -lt 100){$script:spUpPoints.Add($s.Mbps)};DrawGraph
        }
        'done' {
            $r=[pscustomobject]@{Date=(Get-Date -Format 'yyyy-MM-dd HH:mm');Down=[math]::Round($s.Down,1);Up=[math]::Round($s.Up,1);Ping=$s.Ping;Jitter=[math]::Round($s.Jitter,1);Loss=$s.Loss;LoadDown=$s.LoadDown;LoadUp=$s.LoadUp;Server=$s.Server;UsedMB=[math]::Round($s.UsedBytes/1MB);Grade=''}
            $r.Grade=SpeedGrade $r;$script:spResult=$r
            GaugeColor '#FF2D6F' '#FFC23D';SetGauge $r.Down "$(T 'spDown')  Mbps";ShowSpeedResult $r
            $sp.SpNote.Text=T 'spUsed' $r.UsedMB
            SaveSpeed $r;ShowSpeedHistory @(SpeedHistory);EndSpeed
        }
        'error' {$sp.SpGrade.Text=T 'error' $s.Error;$sp.SpGrade.Foreground=Brush '#FF2D6F';SetGauge 0 'Mbps';EndSpeed}
        'stopped' {$sp.SpGrade.Text='';SetGauge 0 'Mbps';EndSpeed}
    }
})
function ResetSpeed {
    $script:spDownPoints.Clear();$script:spUpPoints.Clear();$sp.SpLineDown.Points=$null;$sp.SpLineUp.Points=$null
    foreach($c in $spCard.Values){$c.Value.Text='--'}
    $sp.SpVerdict.Children.Clear();$sp.SpGrade.Text='';$sp.SpGrade.Foreground=Brush '#2BF5C6';$sp.SpServer.Text=''
    SetGauge 0 'Mbps'
}
function ShowSpeedTexts {
    $sp.SpTitle.Text=T 'spTitle';$sp.SpNote.Text=T 'spNote';$sp.SpStart.Content=T $(if($script:speed){'spStop'}else{'spStart'})
    $sp.SpHistHead.Text=T 'spHistory';$sp.SpCopy.Content=T 'bCopy';$sp.SpClear.Content=T 'spClear';$sp.SpBack.Content=T 'bBack'
    foreach($c in $spCard.Values){$c.Head.Text=T $c.Key}
}
function OpenSpeed {
    ShowSpeedTexts;if(-not $script:speed){ResetSpeed;$script:spResult=$null};ShowSpeedHistory @(SpeedHistory)
    $speedView.Visibility='Visible'
}
function CloseSpeed {
    if($script:speed){$script:speed.Stop();EndSpeed}
    $speedView.Visibility='Collapsed'
}
$sp.SpStart.Add_Click({
    if($script:speed){$script:speed.Stop();return}
    ResetSpeed;$sp.SpNote.Text=T 'spNote'
    $script:speed=New-Object BukoSpeed;$script:speed.Start()
    $sp.SpStart.Content=T 'spStop';$spTimer.Start()
})
$sp.SpBack.Add_Click({CloseSpeed})
$sp.SpCopy.Add_Click({
    $r=$script:spResult;if(-not $r){return}
    [Windows.Clipboard]::SetText("BUKO Turbo - $($r.Date)`r`n$(T 'spDown'): $($r.Down) Mbps`r`n$(T 'spUp'): $($r.Up) Mbps`r`nPing: $($r.Ping) ms (jitter $($r.Jitter) ms, $(T 'spLoss') $($r.Loss)%)`r`n$(T 'spGrade'): $($r.Grade)`r`n$($r.Server)")
    $sp.SpNote.Text=T 'spCopied'
})
$sp.SpClear.Add_Click({
    if([Windows.MessageBox]::Show($window,(T 'spClearAsk'),'BUKO Turbo','YesNo','Warning') -eq 'Yes'){
        Remove-Item -LiteralPath $speedFile -ErrorAction SilentlyContinue;ShowSpeedHistory @()
    }
})
