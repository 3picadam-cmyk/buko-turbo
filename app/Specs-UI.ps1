# "My system" screen.
[xml]$specXaml=@"
<Grid xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
      Background="#FC08090F" Visibility="Collapsed">
  <DockPanel Margin="30,22,30,22">
    <DockPanel DockPanel.Dock="Top" Margin="0,0,0,14">
      <Button x:Name="SiBack" DockPanel.Dock="Right" Background="#C4245A" FontWeight="Bold" Margin="8,0,0,0"/>
      <Button x:Name="SiCopy" DockPanel.Dock="Right"/>
      <TextBlock x:Name="SiTitle" FontSize="22" FontWeight="Bold" Foreground="#FF5A36"/>
    </DockPanel>
    <ScrollViewer VerticalScrollBarVisibility="Hidden">
      <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <StackPanel x:Name="SiCol0" Margin="0,0,6,0"/><StackPanel x:Name="SiCol1" Grid.Column="1" Margin="3,0"/><StackPanel x:Name="SiCol2" Grid.Column="2" Margin="6,0,0,0"/>
      </Grid>
    </ScrollViewer>
  </DockPanel>
</Grid>
"@
$specView=[Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $specXaml))
$si=@{};foreach($n in 'SiBack','SiCopy','SiTitle','SiCol0','SiCol1','SiCol2'){$si[$n]=$specView.FindName($n)}
foreach($n in 'SiBack','SiCopy'){$si[$n].Style=$window.FindResource([Windows.Controls.Button])}
[void]$window.FindName('Root').Children.Add($specView)
$script:specRows=New-Object Collections.Generic.List[object]

# Cards go to whichever column is shortest.
function RenderSpecs {
    $columns=@($si.SiCol0,$si.SiCol1,$si.SiCol2);$height=@(0,0,0)
    foreach($c in $columns){$c.Children.Clear()}
    $groups=[ordered]@{}
    foreach($r in $script:specRows){if(-not $groups.Contains($r.Group)){$groups[$r.Group]=New-Object Collections.Generic.List[object]};$groups[$r.Group].Add($r)}
    foreach($name in $groups.Keys){
        $card=New-Object Windows.Controls.Border;$card.Background=Brush '#11121C';$card.CornerRadius=4;$card.Padding='12,9';$card.Margin='0,0,0,9'
        $card.BorderBrush=Brush '#FF2D6F';$card.BorderThickness='0,2,0,0'
        $stack=New-Object Windows.Controls.StackPanel
        $head=New-Object Windows.Controls.TextBlock;$head.Text=$name;$head.FontWeight='Bold';$head.FontSize=14;$head.Foreground=Brush '#FF7A9E';$head.Margin='0,0,0,4'
        [void]$stack.Children.Add($head)
        foreach($r in $groups[$name]){
            $t=New-Object Windows.Controls.TextBlock;$t.TextWrapping='Wrap';$t.FontSize=12;$t.Margin='0,2,0,0'
            $a=New-Object Windows.Documents.Run("$($r.Label)  ");$a.Foreground=Brush '#8E92B2'
            $b=New-Object Windows.Documents.Run($r.Value);$b.Foreground=Brush '#F2F3FF'
            $t.Inlines.Add($a);$t.Inlines.Add($b);[void]$stack.Children.Add($t)
        }
        $card.Child=$stack
        $card.BeginAnimation([Windows.UIElement]::OpacityProperty,(New-Object Windows.Media.Animation.DoubleAnimation(0,1,[Windows.Duration][TimeSpan]::FromSeconds(0.5))))
        $i=[array]::IndexOf($height,[int]($height | Measure-Object -Minimum).Minimum)
        [void]$columns[$i].Children.Add($card);$height[$i]+=2+$groups[$name].Count
    }
}
function SpecLine([string]$line) {
    if($line -eq '@IEND'){RenderSpecs;return}
    $p=$line -split '\|'
    $script:specRows.Add([pscustomobject]@{Group=$p[1];Label=$p[2];Value=$p[3]})
}
function ShowSpecTexts { $si.SiTitle.Text=T 'siTitle';$si.SiCopy.Content=T 'bCopy';$si.SiBack.Content=T 'bBack' }
function OpenSpecs([switch]$NoRead) {
    ShowSpecTexts;$specView.Visibility='Visible'
    if($NoRead -or $script:job){return}
    $script:specRows.Clear();foreach($c in $si.SiCol0,$si.SiCol1,$si.SiCol2){$c.Children.Clear()}
    $wait=New-Object Windows.Controls.TextBlock;$wait.Text=T 'working';$wait.Foreground=Brush '#8E92B2';[void]$si.SiCol0.Children.Add($wait)
    StartJob 'SystemSpecs'
}
$si.SiBack.Add_Click({$specView.Visibility='Collapsed'})
$si.SiCopy.Add_Click({
    if(-not $script:specRows.Count){return}
    $text="BUKO Turbo - $(T 'siTitle')`r`n";$group=''
    foreach($r in $script:specRows){if($r.Group -ne $group){$group=$r.Group;$text+="`r`n[$group]`r`n"};$text+="$($r.Label): $($r.Value)`r`n"}
    [Windows.Clipboard]::SetText($text);$si.SiCopy.Content=T 'spCopied'
})
