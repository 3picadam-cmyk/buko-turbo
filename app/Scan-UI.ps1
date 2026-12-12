# Animated analysis screen laid over the whole window.
[xml]$scanXaml=@"
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      Background="#F808090F" Visibility="Collapsed">
  <Grid Margin="40,30,40,30">
    <Grid.ColumnDefinitions><ColumnDefinition Width="340"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <StackPanel VerticalAlignment="Center">
      <Grid Width="270" Height="270">
        <Ellipse x:Name="R1" Stroke="#FF2D6F" StrokeThickness="6" StrokeDashArray="10 4 2 4" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform/></Ellipse.RenderTransform></Ellipse>
        <Ellipse x:Name="R2" Stroke="#2BF5C6" StrokeThickness="2" Margin="22" StrokeDashArray="3 9" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform/></Ellipse.RenderTransform></Ellipse>
        <Ellipse x:Name="R3" Margin="42" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform/></Ellipse.RenderTransform>
          <Ellipse.Fill><LinearGradientBrush StartPoint="0.5,0" EndPoint="0.5,1"><GradientStop Color="#60FF2D6F" Offset="0"/><GradientStop Color="#00FF2D6F" Offset="0.5"/></LinearGradientBrush></Ellipse.Fill>
        </Ellipse>
        <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
          <TextBlock x:Name="ScanBig" FontSize="54" FontWeight="Bold" Foreground="#F2F3FF" HorizontalAlignment="Center" Text="..."/>
          <TextBlock x:Name="ScanSmall" FontSize="13" Foreground="#8E92B2" HorizontalAlignment="Center"/>
        </StackPanel>
      </Grid>
      <TextBlock x:Name="ScanNote" Foreground="#FFC23D" FontSize="13" TextWrapping="Wrap" TextAlignment="Center" Margin="10,18"/>
    </StackPanel>
    <DockPanel Grid.Column="1" Margin="20,0,0,0">
      <TextBlock x:Name="ScanTitle" DockPanel.Dock="Top" FontSize="24" FontWeight="Bold" Foreground="#FF5A36" Margin="0,0,0,12"/>
      <StackPanel DockPanel.Dock="Bottom" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,12,0,0">
        <Button x:Name="ScanApply" Background="#C4245A" FontWeight="Bold" Margin="0,0,10,0"/>
        <Button x:Name="ScanClose"/>
      </StackPanel>
      <ScrollViewer x:Name="ScanScroll" VerticalScrollBarVisibility="Hidden"><StackPanel x:Name="ScanList"/></ScrollViewer>
    </DockPanel>
  </Grid>
</Grid>
"@
$scanView=[Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $scanXaml))
$sv=@{};foreach($n in 'R1','R2','R3','ScanBig','ScanSmall','ScanNote','ScanTitle','ScanApply','ScanClose','ScanScroll','ScanList'){$sv[$n]=$scanView.FindName($n)}
foreach($n in 'ScanApply','ScanClose'){$sv[$n].Style=$window.FindResource([Windows.Controls.Button])}
[void]$window.FindName('Root').Children.Add($scanView)
$script:scanLines=New-Object Collections.Generic.Queue[string]
$script:scanThen='';$script:scanCount=0;$script:scanApplyNow=$false

function ScanRow([string]$state,[string]$title,[string]$value,[string]$advice) {
    $color=@{ok='#2BF5C6';warn='#FFC23D';info='#8E92B2'}[$state]
    $row=New-Object Windows.Controls.Border
    $row.Background=Brush '#11121C';$row.BorderBrush=Brush $color;$row.BorderThickness='3,0,0,0';$row.Padding='10,4';$row.Margin='0,0,0,4'
    $stack=New-Object Windows.Controls.StackPanel
    $head=New-Object Windows.Controls.TextBlock;$head.TextWrapping='Wrap';$head.FontSize=13
    $a=New-Object Windows.Documents.Run("$(@{ok=[string][char]0x2713;warn='!';info='i'}[$state])  $title   ");$a.Foreground=Brush $color;$a.FontWeight='Bold'
    $b=New-Object Windows.Documents.Run($value);$b.Foreground=Brush '#F2F3FF'
    $head.Inlines.Add($a);$head.Inlines.Add($b);[void]$stack.Children.Add($head)
    if($advice){
        $t=New-Object Windows.Controls.TextBlock;$t.Text=$advice;$t.TextWrapping='Wrap';$t.FontSize=11.5;$t.Foreground=Brush '#8E92B2';$t.Margin='20,1,0,0'
        [void]$stack.Children.Add($t)
    }
    $row.Child=$stack
    $row.BeginAnimation([Windows.UIElement]::OpacityProperty,(New-Object Windows.Media.Animation.DoubleAnimation(0,1,[Windows.Duration][TimeSpan]::FromSeconds(0.35))))
    [void]$sv.ScanList.Children.Add($row);$sv.ScanScroll.ScrollToEnd()
}
function ScanSpin([bool]$on) {
    $p=[Windows.Media.RotateTransform]::AngleProperty
    foreach($r in @(@('R1',0,360,5),@('R2',360,0,3),@('R3',0,360,1.6))){
        $sv[$r[0]].RenderTransform.BeginAnimation($p,$(if($on){Anim $r[1] $r[2] $r[3]}else{$null}))
    }
}
function OpenScan([string]$command,[string]$then='') {
    if($script:job){return}
    $script:scanThen=$then;$script:scanCount=0;$script:scanDone=$false;$script:scanLines.Clear()
    $sv.ScanList.Children.Clear()
    $sv.ScanTitle.Text=T $(if($command -eq 'QuickScan'){'scQuick'}else{'anHead'})
    $sv.ScanBig.Text='...';$sv.ScanSmall.Text=T 'working';$sv.ScanNote.Text=''
    $sv.ScanApply.Visibility='Collapsed';$sv.ScanClose.Visibility='Collapsed'
    $sv.ScanApply.Content=T 'scApply';$sv.ScanClose.Content=T 'bBack'
    $scanView.Visibility='Visible';ScanSpin $true;$reveal.Start()
    if($command){StartJob $command}
}
function CloseScan { $reveal.Stop();ScanSpin $false;$scanView.Visibility='Collapsed' }
function ApplyProfile {
    try{
        $r=(Get-Content -LiteralPath $profileFile -Raw -Encoding UTF8 | ConvertFrom-Json).Recommended
        foreach($k in @($script:Options.Keys)){if($null -ne $r.$k -and $ui[$k].IsEnabled){$ui[$k].IsChecked=[bool]$r.$k;$script:Options[$k]=[bool]$r.$k}}
        SaveOptions;$sv.ScanNote.Text=T 'anApplied';$sv.ScanApply.Visibility='Collapsed'
    }catch{$sv.ScanNote.Text=$_.Exception.Message}
}
function FinishScan([string]$score) {
    ScanSpin $false;$script:scanDone=$true
    if($script:scanThen -eq 'boost'){
        $sv.ScanBig.Text=[string][char]0x2713;$sv.ScanSmall.Text='';$sv.ScanNote.Text=T 'scGo'
        $script:boostAt=(Get-Date).AddSeconds(1.2)
        return
    }
    $reveal.Stop()
    $sv.ScanBig.Text=$score;$sv.ScanSmall.Text=T 'scScore'
    $sv.ScanApply.Visibility='Visible';$sv.ScanClose.Visibility='Visible'
    if($script:scanApplyNow){$script:scanApplyNow=$false;ApplyProfile}
}
# one finding appears at a time, so the scan can be followed
$script:boostAt=$null
$reveal=New-Object Windows.Threading.DispatcherTimer
$reveal.Interval=[TimeSpan]::FromMilliseconds(200)
$reveal.Add_Tick({
    if($script:boostAt){
        if((Get-Date) -ge $script:boostAt -and -not $script:job){$script:boostAt=$null;CloseScan;BoostNow}
        return
    }
    if(-not $script:scanLines.Count){
        if(-not $script:job -and -not $script:scanDone){$reveal.Stop();ScanSpin $false;$sv.ScanSmall.Text='';$sv.ScanClose.Visibility='Visible'}
        return
    }
    $parts=$script:scanLines.Dequeue() -split '\|'
    if($parts[0] -eq '@DONE'){FinishScan $parts[1];return}
    ScanRow $parts[1] $parts[2] $parts[3] $parts[4]
    $script:scanCount++;$sv.ScanBig.Text="$script:scanCount"
})
$sv.ScanClose.Add_Click({CloseScan})
$sv.ScanApply.Add_Click({ApplyProfile})
