# Internet speed test screen: animated gauge, live graph, verdict and history.
if(-not ('BukoSpeed' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'SpeedTest.cs')}
$speedFile=Join-Path $stateDir 'speed-history.json'
[xml]$speedXaml=@"
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      Background="#FF08090F" Visibility="Collapsed">
  <Grid Margin="30,20,30,20">
    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="290"/></Grid.ColumnDefinitions>
    <DockPanel Margin="0,0,22,0">
      <DockPanel DockPanel.Dock="Top">
        <TextBlock x:Name="SpServer" DockPanel.Dock="Right" FontSize="12" Foreground="#8E92B2" VerticalAlignment="Center"/>
        <TextBlock x:Name="SpTitle" FontSize="22" FontWeight="Bold" Foreground="#FF5A36"/>
      </DockPanel>
      <UniformGrid x:Name="SpBig" DockPanel.Dock="Top" Columns="2" Margin="130,12,130,0"/>
      <UniformGrid x:Name="SpCards" DockPanel.Dock="Top" Columns="5" Margin="90,8,90,0"/>
      <TextBlock x:Name="SpNote" DockPanel.Dock="Bottom" FontSize="11" Foreground="#8E92B2" TextWrapping="Wrap" TextAlignment="Center" Margin="0,8,0,0"/>
      <Border DockPanel.Dock="Bottom" Height="3" Background="#1D2032" CornerRadius="2">
        <Rectangle x:Name="SpProgress" HorizontalAlignment="Left" Width="0" Fill="#2BE4F5"/>
      </Border>
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="380"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <StackPanel VerticalAlignment="Center">
          <TextBlock x:Name="SpGrade" FontSize="15" FontWeight="Bold" Foreground="#2BF5C6" TextWrapping="Wrap"/>
          <StackPanel x:Name="SpVerdict" Margin="0,10,0,0"/>
        </StackPanel>
        <Grid Grid.Column="1" Width="380" Height="380" VerticalAlignment="Center">
          <Grid x:Name="SpDial" Opacity="0">
            <Path x:Name="SpTrack" Stroke="#23263A" StrokeThickness="34"/>
            <Path x:Name="SpArc" StrokeThickness="34">
              <Path.Stroke><LinearGradientBrush StartPoint="0,1" EndPoint="1,0"><GradientStop x:Name="SpC1" Color="#1CB5FF" Offset="0"/><GradientStop x:Name="SpC2" Color="#6BFFF0" Offset="1"/></LinearGradientBrush></Path.Stroke>
              <Path.Effect><DropShadowEffect x:Name="SpGlow" Color="#2BE4F5" BlurRadius="28" ShadowDepth="0" Opacity="0.8"/></Path.Effect>
            </Path>
            <Canvas x:Name="SpMarks"/>
            <Canvas>
              <Polygon Points="181,190 186,72 194,72 199,190">
                <Polygon.Fill><LinearGradientBrush StartPoint="0,1" EndPoint="0,0"><GradientStop Color="#00FFFFFF" Offset="0"/><GradientStop Color="#FFFFFFFF" Offset="1"/></LinearGradientBrush></Polygon.Fill>
                <Polygon.RenderTransform><RotateTransform x:Name="SpNeedle" CenterX="190" CenterY="190" Angle="-135"/></Polygon.RenderTransform>
              </Polygon>
            </Canvas>
            <StackPanel VerticalAlignment="Bottom" HorizontalAlignment="Center" Margin="0,0,0,22">
              <TextBlock x:Name="SpValue" FontSize="52" Foreground="#F2F3FF" HorizontalAlignment="Center" Text="0"/>
              <TextBlock x:Name="SpUnit" FontSize="13" Foreground="#8E92B2" HorizontalAlignment="Center" Text="Mbps"/>
            </StackPanel>
          </Grid>
          <Grid x:Name="SpGo" Width="230" Height="230">
            <Ellipse x:Name="SpPulse1" Stroke="#2BE4F5" StrokeThickness="2" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><ScaleTransform/></Ellipse.RenderTransform></Ellipse>
            <Ellipse x:Name="SpPulse2" Stroke="#B06BFF" StrokeThickness="2" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><ScaleTransform/></Ellipse.RenderTransform></Ellipse>
            <Button x:Name="SpStart" Width="200" Height="200" Cursor="Hand" Foreground="#F2F3FF" FontSize="34" FontWeight="Bold">
              <Button.Template><ControlTemplate TargetType="Button">
                <Grid>
                  <Ellipse x:Name="e" Fill="#0E1020" StrokeThickness="5">
                    <Ellipse.Stroke><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#2BE4F5" Offset="0"/><GradientStop Color="#B06BFF" Offset="1"/></LinearGradientBrush></Ellipse.Stroke>
                  </Ellipse>
                  <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                </Grid>
                <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="e" Property="Fill" Value="#1B2040"/></Trigger></ControlTemplate.Triggers>
              </ControlTemplate></Button.Template>
            </Button>
          </Grid>
          <Button x:Name="SpStop" VerticalAlignment="Bottom" HorizontalAlignment="Right" Visibility="Collapsed"/>
        </Grid>
        <Border Grid.Column="2" Background="#11121C" CornerRadius="4" Height="170" Padding="8" VerticalAlignment="Center">
          <Canvas x:Name="SpGraph" ClipToBounds="True">
            <Polyline x:Name="SpLineDown" Stroke="#2BE4F5" StrokeThickness="2.5"/>
            <Polyline x:Name="SpLineUp" Stroke="#B06BFF" StrokeThickness="2.5"/>
          </Canvas>
        </Border>
      </Grid>
    </DockPanel>
    <DockPanel Grid.Column="1">
      <TextBlock x:Name="SpHistHead" DockPanel.Dock="Top" FontWeight="Bold" Foreground="#FF7A9E" Margin="0,0,0,8"/>
      <StackPanel DockPanel.Dock="Bottom">
        <UniformGrid Columns="2" Margin="-2,8,-2,0"><Button x:Name="SpCopy" Margin="2"/><Button x:Name="SpClear" Margin="2"/></UniformGrid>
        <Button x:Name="SpBack" Margin="0,4,0,0" Background="#C4245A" FontWeight="Bold"/>
      </StackPanel>
      <Canvas x:Name="SpBars" DockPanel.Dock="Top" Height="64" Margin="0,0,0,8" ClipToBounds="True"/>
      <ScrollViewer VerticalScrollBarVisibility="Hidden"><StackPanel x:Name="SpHistory"/></ScrollViewer>
    </DockPanel>
  </Grid>
</Grid>
"@
$speedView=[Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $speedXaml))
$sp=@{};foreach($n in 'SpBig','SpProgress','SpDial','SpGo','SpStop','SpPulse1','SpPulse2','SpGlow','SpTitle','SpServer','SpNote','SpStart','SpTrack','SpArc','SpMarks','SpNeedle','SpValue','SpUnit','SpCards','SpGrade','SpVerdict','SpGraph','SpLineDown','SpLineUp','SpHistHead','SpCopy','SpClear','SpBack','SpBars','SpHistory'){$sp[$n]=$speedView.FindName($n)}
foreach($n in 'SpStop','SpCopy','SpClear','SpBack'){$sp[$n].Style=$window.FindResource([Windows.Controls.Button])}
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
    New-Object Windows.Point((190+$r*[math]::Cos($a)),(190+$r*[math]::Sin($a)))
}
function ArcGeometry([double]$to) {
    if($to -le -134.5){return $null}
    $fig=New-Object Windows.Media.PathFigure;$fig.StartPoint=GaugePoint -135 168
    $seg=New-Object Windows.Media.ArcSegment((GaugePoint $to 168),(New-Object Windows.Size(168,168)),0,(($to+135) -gt 180),'Clockwise',$true)
    $fig.Segments.Add($seg)
    $g=New-Object Windows.Media.PathGeometry;$g.Figures.Add($fig);$g
}
$sp.SpTrack.Data=ArcGeometry 135
for($i=0;$i -lt $spScale.Count;$i++){
    $p=GaugePoint (-135+270/($spScale.Count-1)*$i) 130
    $t=New-Object Windows.Controls.TextBlock;$t.Text="$($spScale[$i])";$t.FontSize=14;$t.FontWeight='Bold';$t.Foreground=Brush '#C9CCE4';$t.Width=40;$t.TextAlignment='Center'
    [Windows.Controls.Canvas]::SetLeft($t,$p.X-20);[Windows.Controls.Canvas]::SetTop($t,$p.Y-8)
    [void]$sp.SpMarks.Children.Add($t)
}

# ---- Result boxes: two big ones, five small ones ----
$spCard=@{}
function NewCard($panel,[string]$name,[string]$key,[string]$mark,[string]$color,[double]$size) {
    $b=New-Object Windows.Controls.Border;$b.Background=Brush '#11121C';$b.CornerRadius=8;$b.Margin='4,0';$b.Padding='6,5';$b.BorderBrush=Brush '#2A2E46';$b.BorderThickness=1
    $s=New-Object Windows.Controls.StackPanel
    $h=New-Object Windows.Controls.TextBlock;$h.FontSize=11;$h.Foreground=Brush '#8E92B2';$h.HorizontalAlignment='Center';$h.TextTrimming='CharacterEllipsis'
    $v=New-Object Windows.Controls.TextBlock;$v.FontSize=$size;$v.Foreground=Brush $color;$v.HorizontalAlignment='Center';$v.Text='--'
    [void]$s.Children.Add($h);[void]$s.Children.Add($v);$b.Child=$s
    [void]$panel.Children.Add($b);$spCard[$name]=@{Head=$h;Value=$v;Key=$key;Mark=$mark;Box=$b;Color=$color}
}
NewCard $sp.SpBig 'down' 'spDown' "$([char]0x2193) " '#2BE4F5' 34
NewCard $sp.SpBig 'up' 'spUp' "$([char]0x2191) " '#B06BFF' 34
NewCard $sp.SpCards 'ping' 'spPing' '' '#FFC23D' 17
NewCard $sp.SpCards 'load' 'spPing' "$([char]0x2193) " '#2BE4F5' 17
NewCard $sp.SpCards 'loadup' 'spPing' "$([char]0x2191) " '#B06BFF' 17
NewCard $sp.SpCards 'jitter' 'spJitter' '' '#F2F3FF' 17
NewCard $sp.SpCards 'loss' 'spLoss' '' '#F2F3FF' 17
function LightCard([string]$name) {
    foreach($k in 'down','up'){$spCard[$k].Box.BorderBrush=Brush $(if($k -eq $name){$spCard[$k].Color}else{'#2A2E46'})}
}

$script:speed=$null;$script:spResult=$null
$script:spDownPoints=New-Object Collections.Generic.List[double];$script:spUpPoints=New-Object Collections.Generic.List[double]

# speeds keep one decimal; delays stay whole unless tiny
function Num([double]$v) { if($v -lt 0){'--'}else{'{0:0.0}' -f $v} }
function Ms([double]$v) { if($v -lt 0){'--'}elseif($v -lt 10){'{0:0.0}' -f $v}else{'{0:0}' -f $v} }
function SetCard([string]$name,[string]$text) { $spCard[$name].Value.Text=$text }
$script:spTarget=0.0;$script:spShown=0.0
function PaintGauge([double]$v) {
    $angle=GaugeAngle $v
    $sp.SpArc.Data=ArcGeometry $angle;$sp.SpNeedle.Angle=$angle;$sp.SpValue.Text=Num $v
}
function SetGauge([double]$v,[string]$unit) { $script:spTarget=$v;$sp.SpUnit.Text=$unit }
$spFrame=New-Object Windows.Threading.DispatcherTimer
$spFrame.Interval=[TimeSpan]::FromMilliseconds(16)
$spFrame.Add_Tick({
    $gap=$script:spTarget-$script:spShown
    if([math]::Abs($gap) -lt 0.05){if($gap){$script:spShown=$script:spTarget;PaintGauge $script:spShown};return}
    $script:spShown+=$gap*0.14;PaintGauge $script:spShown
})
function GaugeColor([string]$a,[string]$b) {
    $sp.SpC1.Color=[Windows.Media.ColorConverter]::ConvertFromString($a);$sp.SpC2.Color=[Windows.Media.ColorConverter]::ConvertFromString($b)
    $sp.SpGlow.Color=$sp.SpC1.Color;$sp.SpProgress.Fill=Brush $a
}
$sp.SpC1=$speedView.FindName('SpC1');$sp.SpC2=$speedView.FindName('SpC2')

function Fade($element,[double]$to) {
    $element.BeginAnimation([Windows.UIElement]::OpacityProperty,(New-Object Windows.Media.Animation.DoubleAnimation($to,[Windows.Duration][TimeSpan]::FromSeconds(0.45))))
}
# rings breathing around the start button
function PulseGo([bool]$on) {
    $delay=0
    foreach($ring in $sp.SpPulse1,$sp.SpPulse2){
        $grow=$null;$fade=$null
        if($on){
            $grow=Anim 0.88 1.3 2;$grow.BeginTime=[TimeSpan]::FromSeconds($delay)
            $fade=Anim 0.8 0 2;$fade.BeginTime=$grow.BeginTime
        }
        $ring.Opacity=0
        $ring.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty,$grow)
        $ring.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty,$grow)
        $ring.BeginAnimation([Windows.UIElement]::OpacityProperty,$fade)
        $delay+=1
    }
}
# running: the dial is shown; idle: the start button
function DialMode([bool]$running) {
    $sp.SpGo.Visibility=$(if($running){'Collapsed'}else{'Visible'})
    $sp.SpStop.Visibility=$(if($running){'Visible'}else{'Collapsed'})
    Fade $sp.SpDial $(if($running){1}else{0})
    if(-not $running){Fade $sp.SpGo 1}
    PulseGo (-not $running)
}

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
    SetCard 'ping' $(if($r.Ping -ge 0){"$(Ms $r.Ping) ms"}else{'--'})
    SetCard 'jitter' $(if($r.Ping -ge 0){"$(Ms $r.Jitter) ms"}else{'--'})
    SetCard 'loss' $(if($r.Ping -ge 0){"$([math]::Round($r.Loss))%"}else{'--'})
    SetCard 'load' $(if($r.LoadDown -ge 0){"$(Ms $r.LoadDown) ms"}else{'--'})
    SetCard 'loadup' $(if($r.LoadUp -ge 0){"$(Ms $r.LoadUp) ms"}else{'--'})
    $grade=SpeedGrade $r
    $sp.SpGrade.Text=if($grade -eq '?'){''}else{"$(T 'spGrade'): $grade  -  $(T "spGrade$grade")"}
    $sp.SpGrade.Foreground=Brush @{A='#2BF5C6';B='#2BF5C6';C='#FFC23D';D='#FF2D6F';'?'='#8E92B2'}[$grade]
    $sp.SpVerdict.Children.Clear()
    foreach($line in @(@(($r.Down -ge 25),'spUse4k'),@(($r.Up -ge 8),'spUseLive'),@(($r.Up -ge 3),'spUseCall'),@(($r.Down -ge 100),'spUseGet'))){
        $t=New-Object Windows.Controls.TextBlock;$t.FontSize=12.5;$t.TextWrapping='Wrap'
        $t.Text="$(if($line[0]){[string][char]0x2713}else{[string][char]0x2717})  $(T $line[1])";$t.Foreground=Brush $(if($line[0]){'#D3D6F0'}else{'#FF7A9E'})
        [void]$sp.SpVerdict.Children.Add($t)
    }
    if($r.Down -gt 0){
        $t=New-Object Windows.Controls.TextBlock;$t.FontSize=12.5;$t.Foreground=Brush '#8E92B2';$t.Margin='0,3,0,0';$t.TextWrapping='Wrap'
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
        $t.Inlines.Add((New-Object Windows.Documents.Run("$([char]0x2193) $(Num $r.Down)   $([char]0x2191) $(Num $r.Up) Mbps   $(if($r.Ping -ge 0){"$(Ms $r.Ping) ms"})")))
        $b.Child=$t
        $b.Add_MouseLeftButtonUp({param($s,$e) if(-not $script:speed){$script:spResult=$s.Tag;ShowSpeedResult $s.Tag}})
        [void]$sp.SpHistory.Children.Add($b)
    }
}

# ---- Run ----
$spTimer=New-Object Windows.Threading.DispatcherTimer
$spTimer.Interval=[TimeSpan]::FromMilliseconds(100)
function EndSpeed {
    $spTimer.Stop();$spFrame.Stop();$script:speed=$null
    $sp.SpStart.Content=T $(if($script:spResult){'spAgain'}else{'spStart'})
    $sp.SpProgress.Width=0;LightCard '';DialMode $false
}
$spTimer.Add_Tick({
    $s=$script:speed;if(-not $s){return}
    if($s.Server){$sp.SpServer.Text=$s.Server}
    if($s.Phase -eq 'down' -or $s.Phase -eq 'up'){$sp.SpProgress.Width=$sp.SpProgress.Parent.ActualWidth*$s.Progress}
    if($s.Ping -ge 0){SetCard 'ping' "$(Ms $s.Ping) ms";SetCard 'jitter' "$(Ms $s.Jitter) ms";SetCard 'loss' "$([math]::Round($s.Loss))%"}
    switch($s.Phase){
        'ping' {$sp.SpGrade.Text="$(T 'spPinging')  $([math]::Round($s.Progress*100))%"}
        'down' {
            LightCard 'down';GaugeColor '#1CB5FF' '#6BFFF0';SetGauge $s.Mbps "$(T 'spDown')  Mbps"
            SetCard 'down' "$(Num $s.Mbps) Mbps";$sp.SpGrade.Text="$(T 'spDowning')  $([math]::Round($s.Progress*100))%"
            if($script:spDownPoints.Count -lt 100){$script:spDownPoints.Add($s.Mbps)};DrawGraph
        }
        'up' {
            LightCard 'up';GaugeColor '#7B4DFF' '#E07BFF';SetGauge $s.Mbps "$(T 'spUp')  Mbps"
            SetCard 'down' "$(Num $s.Down) Mbps";SetCard 'up' "$(Num $s.Mbps) Mbps";$sp.SpGrade.Text="$(T 'spUping')  $([math]::Round($s.Progress*100))%"
            if($script:spUpPoints.Count -lt 100){$script:spUpPoints.Add($s.Mbps)};DrawGraph
        }
        'done' {
            $r=[pscustomobject]@{Date=(Get-Date -Format 'yyyy-MM-dd HH:mm');Down=[math]::Round($s.Down,1);Up=[math]::Round($s.Up,1);Ping=$s.Ping;Jitter=[math]::Round($s.Jitter,1);Loss=$s.Loss;LoadDown=$s.LoadDown;LoadUp=$s.LoadUp;Server=$s.Server;UsedMB=[math]::Round($s.UsedBytes/1MB);Grade=''}
            $r.Grade=SpeedGrade $r;$script:spResult=$r
            ShowSpeedResult $r
            $sp.SpNote.Text=T 'spUsed' $r.UsedMB
            SaveSpeed $r;ShowSpeedHistory @(SpeedHistory);EndSpeed
        }
        'error' {$sp.SpGrade.Text=$(if($s.Limited){T 'spLimit'}else{T 'error' $s.Error});$sp.SpGrade.Foreground=Brush '#FF2D6F';EndSpeed}
        'stopped' {$sp.SpGrade.Text='';EndSpeed}
    }
})
function ResetSpeed {
    $script:spDownPoints.Clear();$script:spUpPoints.Clear();$sp.SpLineDown.Points=$null;$sp.SpLineUp.Points=$null
    foreach($c in $spCard.Values){$c.Value.Text='--'}
    $sp.SpVerdict.Children.Clear();$sp.SpGrade.Text='';$sp.SpGrade.Foreground=Brush '#2BF5C6';$sp.SpServer.Text=''
    $script:spTarget=0.0;$script:spShown=0.0;$sp.SpUnit.Text='Mbps';PaintGauge 0
}
function ShowSpeedTexts {
    $sp.SpTitle.Text=T 'spTitle';$sp.SpNote.Text=T 'spNote';$sp.SpStart.Content=T $(if($script:spResult){'spAgain'}else{'spStart'});$sp.SpStop.Content=T 'spStop'
    $sp.SpHistHead.Text=T 'spHistory';$sp.SpCopy.Content=T 'bCopy';$sp.SpClear.Content=T 'spClear';$sp.SpBack.Content=T 'bBack'
    foreach($c in $spCard.Values){$c.Head.Text=$c.Mark+(T $c.Key)}
}
function OpenSpeed {
    if(-not $script:speed){$script:spResult=$null;ResetSpeed;DialMode $false}
    ShowSpeedTexts;ShowSpeedHistory @(SpeedHistory)
    $speedView.Visibility='Visible'
}
function CloseSpeed {
    if($script:speed){$script:speed.Stop();EndSpeed}
    PulseGo $false;$speedView.Visibility='Collapsed'
}
$sp.SpStart.Add_Click({
    if($script:speed){return}
    $script:spResult=$null;ResetSpeed;$sp.SpNote.Text=T 'spNote'
    $script:speed=New-Object BukoSpeed;$script:speed.Start()
    DialMode $true;$spFrame.Start();$spTimer.Start()
})
$sp.SpStop.Add_Click({if($script:speed){$script:speed.Stop()}})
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
