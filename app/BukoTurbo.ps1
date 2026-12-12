param([string]$Snapshot,[switch]$SelfTest,[switch]$Demo,[switch]$Hidden,[string]$Tab)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
$mutex=$null
try{
# Kendi uygulama kimligi: gorev cubugunda PowerShell degil BUKO simgesi gorunur.
Add-Type -Namespace Buko -Name Shell -MemberDefinition '[DllImport("shell32.dll", CharSet=CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);'
[void][Buko.Shell]::SetCurrentProcessExplicitAppUserModelID('Buko.Turbo')
$created=$false
$mutex=New-Object Threading.Mutex($true,'Local\BukoTurbo',[ref]$created)
$showEvent=New-Object Threading.EventWaitHandle($false,[Threading.EventResetMode]::AutoReset,'Local\BukoTurboShow')
# Zaten aciksa (tepside) onu one getir.
if(-not $created -and -not $Snapshot -and -not $SelfTest){[void]$showEvent.Set();exit}

$stateDir=Join-Path $env:LOCALAPPDATA 'BukoTurbo'
. (Join-Path $PSScriptRoot 'Motor.ps1')   # arayuz yalniz okuma islevleri icin kullanir

# Isler ayri calisma alaninda yurur; pencere ve animasyon donmaz.
$queue=[Collections.Concurrent.ConcurrentQueue[string]]::new()
$runspace=[RunspaceFactory]::CreateRunspace()
$runspace.ApartmentState='STA';$runspace.ThreadOptions='ReuseThread';$runspace.Open()
$runspace.SessionStateProxy.SetVariable('queue',$queue)
$runspace.SessionStateProxy.SetVariable('root',$PSScriptRoot)
$runspace.SessionStateProxy.SetVariable('stateDir',$stateDir)
$init=[PowerShell]::Create();$init.Runspace=$runspace
[void]$init.AddScript({
    $ErrorActionPreference='Stop'
    . (Join-Path $root 'Motor.ps1')
    $script:LogSink={param($m) if($null -ne $m){$queue.Enqueue([string]$m)}}
})
[void]$init.Invoke()
if($init.HadErrors){throw ($init.Streams.Error | Out-String)}
$init.Dispose()

[xml]$xaml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="BUKO Turbo" WindowStyle="None" ResizeMode="CanMinimize" Background="#08090F" Foreground="#F2F3FF"
        FontFamily="Bahnschrift, Segoe UI" WindowStartupLocation="CenterScreen">
  <Window.Resources>
    <LinearGradientBrush x:Key="Neon" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#FF2D6F" Offset="0"/><GradientStop Color="#FF5A36" Offset="0.6"/><GradientStop Color="#FFC23D" Offset="1"/>
    </LinearGradientBrush>
    <DrawingBrush x:Key="Stripes" TileMode="Tile" Viewport="0,0,14,14" ViewportUnits="Absolute">
      <DrawingBrush.Drawing><GeometryDrawing Geometry="M0,14 L14,0"><GeometryDrawing.Pen><Pen Brush="#12FF1F3D" Thickness="2"/></GeometryDrawing.Pen></GeometryDrawing></DrawingBrush.Drawing>
    </DrawingBrush>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#171927"/><Setter Property="Foreground" Value="#F2F3FF"/>
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="14,8"/>
      <Setter Property="Template"><Setter.Value>
        <ControlTemplate TargetType="Button">
          <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="3" Padding="{TemplateBinding Padding}" BorderBrush="#33365A" BorderThickness="1">
            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
          </Border>
          <ControlTemplate.Triggers>
            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#FF2D6F"/></Trigger>
            <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#FF2D6F"/></Trigger>
            <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.35"/></Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate>
      </Setter.Value></Setter>
    </Style>
    <Style x:Key="Foot" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Margin" Value="3,0"/><Setter Property="Padding" Value="2,4"/><Setter Property="FontSize" Value="11"/>
      <Setter Property="ContentTemplate"><Setter.Value><DataTemplate>
        <StackPanel>
          <TextBlock Text="{Binding Tag, RelativeSource={RelativeSource AncestorType=Button}}" FontFamily="Segoe MDL2 Assets" FontSize="14" HorizontalAlignment="Center" Foreground="#FF7A9E"/>
          <TextBlock Text="{Binding}" HorizontalAlignment="Center" Margin="0,2,0,0"/>
        </StackPanel>
      </DataTemplate></Setter.Value></Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#D3D6F0"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,4"/><Setter Property="FontSize" Value="13"/>
      <Setter Property="Template"><Setter.Value>
        <ControlTemplate TargetType="CheckBox">
          <DockPanel Background="Transparent">
            <Border x:Name="track" DockPanel.Dock="Right" Width="38" Height="18" CornerRadius="2" Background="#23253A" Margin="10,0,0,0">
              <Border x:Name="knob" Width="15" Height="12" CornerRadius="1" Background="#6A6F99" HorizontalAlignment="Left" Margin="3,0"/>
            </Border>
            <ContentPresenter VerticalAlignment="Center"/>
          </DockPanel>
          <ControlTemplate.Triggers>
            <Trigger Property="IsChecked" Value="True">
              <Setter TargetName="track" Property="Background" Value="{StaticResource Neon}"/>
              <Setter TargetName="knob" Property="HorizontalAlignment" Value="Right"/>
              <Setter TargetName="knob" Property="Background" Value="White"/>
            </Trigger>
            <Trigger Property="IsKeyboardFocused" Value="True"><Setter Property="Foreground" Value="#FFC23D"/></Trigger>
            <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.35"/></Trigger>
          </ControlTemplate.Triggers>
        </ControlTemplate>
      </Setter.Value></Setter>
    </Style>
    <Style TargetType="ProgressBar">
      <Setter Property="Height" Value="7"/><Setter Property="Maximum" Value="100"/><Setter Property="Margin" Value="0,4,0,12"/>
      <Setter Property="Template"><Setter.Value>
        <ControlTemplate TargetType="ProgressBar">
          <Grid><Border x:Name="PART_Track" Background="#23253A"/><Border x:Name="PART_Indicator" Background="{StaticResource Neon}" HorizontalAlignment="Left"/></Grid>
        </ControlTemplate>
      </Setter.Value></Setter>
    </Style>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="#11121C"/><Setter Property="CornerRadius" Value="4"/>
      <Setter Property="BorderBrush" Value="#262842"/><Setter Property="BorderThickness" Value="1"/><Setter Property="Padding" Value="14,12"/>
    </Style>
    <Style x:Key="Head" TargetType="TextBlock"><Setter Property="FontSize" Value="12"/><Setter Property="Foreground" Value="#FF7A9E"/><Setter Property="Margin" Value="0,0,0,8"/></Style>
  </Window.Resources>
  <Viewbox Stretch="Uniform">
  <Border Width="1200" Height="740" Background="#08090F" BorderBrush="{StaticResource Neon}" BorderThickness="2">
   <Grid x:Name="Root" Background="{StaticResource Stripes}">
    <Ellipse Width="900" Height="700" HorizontalAlignment="Left" VerticalAlignment="Top" Margin="-380,-330,0,0" IsHitTestVisible="False">
      <Ellipse.Fill><RadialGradientBrush><GradientStop Color="#387C3AED" Offset="0"/><GradientStop Color="#007C3AED" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
    </Ellipse>
    <Grid Margin="22,14,22,16">
      <Grid.RowDefinitions><RowDefinition Height="54"/><RowDefinition Height="466"/><RowDefinition Height="126"/><RowDefinition Height="*"/></Grid.RowDefinitions>

      <DockPanel x:Name="Header" Background="Transparent">
        <Button x:Name="Close" DockPanel.Dock="Right" Content="✕" Width="42" Height="32" Padding="0"/>
        <Button x:Name="Min" DockPanel.Dock="Right" Content="—" Width="42" Height="32" Padding="0" Margin="0,0,8,0"/>
        <UniformGrid x:Name="Langs" DockPanel.Dock="Right" Rows="1" Margin="0,0,16,0" VerticalAlignment="Center"/>
        <Border x:Name="Badge" DockPanel.Dock="Right" CornerRadius="2" Padding="16,6" Margin="0,0,16,0" VerticalAlignment="Center">
          <TextBlock x:Name="BadgeText" FontWeight="Bold" FontSize="12"/>
        </Border>
        <StackPanel Orientation="Horizontal">
          <Border Background="{StaticResource Neon}" Width="8" Margin="0,8,12,8"/>
          <TextBlock Text="BUKO" FontSize="34" FontWeight="Bold" Foreground="{StaticResource Neon}" VerticalAlignment="Center"/>
          <TextBlock Text=" TURBO" FontSize="34" FontWeight="Light" VerticalAlignment="Center"/>
          <TextBlock x:Name="Os" Margin="16,0,0,12" VerticalAlignment="Bottom" Foreground="#8E92B2" FontSize="12"/>
          <Button x:Name="Update" Visibility="Collapsed" Margin="14,0,0,0" Padding="10,4" VerticalAlignment="Center" Background="#C4245A" FontWeight="Bold" FontSize="12"/>
        </StackPanel>
      </DockPanel>

      <Grid Grid.Row="1" Margin="0,6,0,0">
        <Grid.ColumnDefinitions><ColumnDefinition Width="290"/><ColumnDefinition Width="*"/><ColumnDefinition Width="370"/></Grid.ColumnDefinitions>

        <StackPanel>
          <Border Style="{StaticResource Card}">
            <StackPanel>
              <TextBlock Style="{StaticResource Head}" Text="{{live}}"/>
              <TextBlock x:Name="CpuVal" Text="{{cpu}}"/><ProgressBar x:Name="CpuBar"/>
              <TextBlock x:Name="GpuVal" Text="{{gpu}}"/><ProgressBar x:Name="GpuBar"/>
              <TextBlock x:Name="RamVal" Text="RAM"/><ProgressBar x:Name="RamBar"/>
              <TextBlock x:Name="TempVal" Foreground="#8E92B2" FontSize="12" Text=" "/>
            </StackPanel>
          </Border>
          <Border Style="{StaticResource Card}" Margin="0,10,0,0">
            <StackPanel>
              <TextBlock x:Name="FpsGame" Style="{StaticResource Head}" Text="{{fpsCompare}}"/>
              <UniformGrid Columns="2">
                <StackPanel><TextBlock Text="{{turboOff}}" FontSize="11" Foreground="#8E92B2"/><TextBlock x:Name="FpsOff" Text="--" FontSize="46" FontWeight="Bold"/></StackPanel>
                <StackPanel><TextBlock Text="{{turboOn}}" FontSize="11" Foreground="#8E92B2"/><TextBlock x:Name="FpsOn" Text="--" FontSize="46" FontWeight="Bold" Foreground="#2BF5C6"/></StackPanel>
              </UniformGrid>
              <TextBlock x:Name="FpsDelta" TextWrapping="Wrap" FontSize="12" Foreground="#FFC23D" Text=" "/>
            </StackPanel>
          </Border>
        </StackPanel>

        <StackPanel Grid.Column="1" VerticalAlignment="Center">
          <Grid Width="320" Height="320">
            <Ellipse x:Name="Glow" Width="320" Height="320" Opacity="0.35">
              <Ellipse.Fill><RadialGradientBrush><GradientStop Color="#FF2D6F" Offset="0.4"/><GradientStop Color="#00FF2D6F" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
            </Ellipse>
            <Ellipse Width="296" Height="296" Stroke="#33365A" StrokeThickness="10" StrokeDashArray="0.15 0.55"/>
            <Ellipse x:Name="Ring1" Width="266" Height="266" Stroke="{StaticResource Neon}" StrokeThickness="6"
                     StrokeDashArray="26 8 3 8" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform/></Ellipse.RenderTransform></Ellipse>
            <Ellipse x:Name="Ring2" Width="236" Height="236" Stroke="#FFC23D" StrokeThickness="2" Opacity="0.6"
                     StrokeDashArray="1 5" RenderTransformOrigin="0.5,0.5"><Ellipse.RenderTransform><RotateTransform/></Ellipse.RenderTransform></Ellipse>
            <Button x:Name="Turbo" Width="212" Height="212">
              <Button.Template>
                <ControlTemplate TargetType="Button">
                  <Grid>
                    <Ellipse x:Name="core" Stroke="{StaticResource Neon}" StrokeThickness="4">
                      <Ellipse.Fill><RadialGradientBrush><GradientStop Color="#3A1240" Offset="0"/><GradientStop Color="#0E0A1C" Offset="1"/></RadialGradientBrush></Ellipse.Fill>
                    </Ellipse>
                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                  </Grid>
                  <ControlTemplate.Triggers>
                    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="core" Property="StrokeThickness" Value="8"/></Trigger>
                    <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="core" Property="StrokeThickness" Value="8"/></Trigger>
                  </ControlTemplate.Triggers>
                </ControlTemplate>
              </Button.Template>
              <StackPanel>
                <TextBlock x:Name="TurboIcon" Text="⚡" FontSize="50" HorizontalAlignment="Center" Foreground="#FFC23D"/>
                <TextBlock x:Name="TurboText" Text="{{boost}}" FontSize="27" FontWeight="Bold" HorizontalAlignment="Center"/>
              </StackPanel>
            </Button>
          </Grid>
          <TextBlock x:Name="Status" HorizontalAlignment="Center" Foreground="#8E92B2" Margin="10,8" TextAlignment="Center" TextWrapping="Wrap" Height="38"/>
          <Button x:Name="Restore" Content="{{restore}}" Width="290" Padding="0,12" FontWeight="Bold" FontSize="16"/>
          <TextBlock x:Name="FpsResult" HorizontalAlignment="Center" Margin="0,6,0,0" FontSize="13" Foreground="#FFC23D" Visibility="Collapsed"/>
        </StackPanel>

        <Border Grid.Column="2" Style="{StaticResource Card}">
          <DockPanel>
            <DockPanel DockPanel.Dock="Top" Margin="0,0,0,8">
              <Button x:Name="TabApp" DockPanel.Dock="Right" Content="&#xE713;" FontFamily="Segoe MDL2 Assets" Width="34" Padding="0"/>
              <UniformGrid Columns="4">
              <Button x:Name="TabSet" Content="{{tabSet}}" Padding="1,6" FontSize="11"/>
              <Button x:Name="TabMon" Content="{{tabMon}}" Padding="1,6" FontSize="11"/>
              <Button x:Name="TabOv" Content="{{tabOv}}" Padding="1,6" FontSize="11"/>
              <Button x:Name="TabKeys" Content="{{tabKeys}}" Padding="1,6" FontSize="11"/>
            </UniformGrid>
            </DockPanel>
            <Grid>
              <StackPanel x:Name="PanelSet">
                <CheckBox x:Name="Apps" Content="{{o_Apps}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="CpuBoost" Content="{{o_CpuBoost}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Throttle" Content="{{o_Throttle}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Refresh" Content="{{o_Refresh}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="AI" Content="{{o_AI}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Launchers" Content="{{o_Launchers}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Extra" Content="{{o_Extra}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Monitor" Content="{{o_Monitor}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Power" Content="{{o_Power}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Tweaks" Content="{{o_Tweaks}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Services" Content="{{o_Services}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Wsl" Content="{{o_Wsl}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Priority" Content="{{o_Priority}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="AutoGame" Content="{{o_AutoGame}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="InGame" Content="{{o_InGame}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Gpu" Content="{{o_Gpu}}" Margin="0,2" FontSize="12"/>
                <CheckBox x:Name="Ram" Content="{{o_Ram}}" Margin="0,2" FontSize="12"/>
              </StackPanel>
              <StackPanel x:Name="PanelMon" Visibility="Collapsed">
                <TextBlock Style="{StaticResource Head}" Text="{{monHead}}"/>
                <StackPanel x:Name="MonitorList"/>
                <TextBlock Foreground="#8E92B2" FontSize="12" TextWrapping="Wrap" Margin="0,8,0,16" Text="{{monHint}}"/>
                <Button x:Name="ScreensNow" Content="{{monNow}}" Margin="0,0,0,8"/>
                <Button x:Name="ScreensBack" Content="{{monBack}}"/>
              </StackPanel>
              <StackPanel x:Name="PanelOv" Visibility="Collapsed">
                <Button x:Name="OvMaster" FontWeight="Bold" Padding="4,4" Margin="0,0,0,6" ToolTip="{{ovHint}}"/>
                <TextBlock Style="{StaticResource Head}" Text="{{ovCorner}}" Margin="0,0,0,4"/>
                <UniformGrid Columns="4" Margin="0,0,0,8">
                  <Button x:Name="CornerTL" Content="◤" Padding="0,3" Margin="0,0,4,0"/><Button x:Name="CornerTR" Content="◥" Padding="0,3" Margin="0,0,4,0"/>
                  <Button x:Name="CornerBL" Content="◣" Padding="0,3" Margin="0,0,4,0"/><Button x:Name="CornerBR" Content="◢" Padding="0,3"/>
                </UniformGrid>
                <Button x:Name="OverlayScreen" Padding="2,4" Margin="0,0,0,4"/>
                <UniformGrid Columns="2" Margin="0,0,0,8">
                  <Button x:Name="OvSize" Padding="2,4" Margin="0,0,4,0"/><Button x:Name="OvAlphaButton" Padding="2,4"/>
                </UniformGrid>
                <TextBlock Style="{StaticResource Head}" Text="{{ovShow}}" Margin="0,0,0,4"/>
                <UniformGrid x:Name="ItemList" Columns="2"/>
                <UniformGrid Columns="2" Margin="0,6,0,4">
                  <Button x:Name="OvOnly" Content="{{ovOnly}}" Padding="2,4" Margin="0,0,4,0"/><Button x:Name="OvAll" Content="{{ovAll}}" Padding="2,4"/>
                </UniformGrid>
              </StackPanel>
              <StackPanel x:Name="PanelApp" Visibility="Collapsed">
                <TextBlock Style="{StaticResource Head}" Text="{{asLang}}" Margin="0,0,0,4"/>
                <UniformGrid x:Name="Langs2" Columns="3" Margin="0,0,0,10"/>
                <TextBlock Style="{StaticResource Head}" Text="{{asProgram}}" Margin="0,0,0,4"/>
                <CheckBox x:Name="AsStart" Content="{{autoStart}}" Margin="0,3" FontSize="12"/>
                <CheckBox x:Name="AsUpdate" Content="{{asUpdate}}" Margin="0,3" FontSize="12"/>
                <CheckBox x:Name="AsSummary" Content="{{asSummary}}" Margin="0,3" FontSize="12"/>
                <CheckBox x:Name="AsTray" Content="{{asTray}}" Margin="0,3" FontSize="12"/>
                <UniformGrid Columns="2" Margin="-2,10,-2,0">
                  <Button x:Name="AsCheck" Content="{{upCheck}}" FontSize="11.5" Padding="4,5" Margin="2"/>
                  <Button x:Name="AsShortcut" Content="{{asShortcut}}" FontSize="11.5" Padding="4,5" Margin="2"/>
                  <Button x:Name="AsTemp" Content="{{asTemp}}" FontSize="11.5" Padding="4,5" Margin="2"/>
                  <Button x:Name="AsReport" Content="{{copyReport}}" FontSize="11.5" Padding="4,5" Margin="2"/>
                  <Button x:Name="AsFolder" Content="{{asFolder}}" FontSize="11.5" Padding="4,5" Margin="2"/>
                  <Button x:Name="AsWeb" Content="{{asWeb}}" FontSize="11.5" Padding="4,5" Margin="2"/>
                </UniformGrid>
                <TextBlock x:Name="AsVersion" Foreground="#8E92B2" FontSize="11" Margin="0,10,0,0"/>
              </StackPanel>
              <StackPanel x:Name="PanelKeys" Visibility="Collapsed">
                <TextBlock Style="{StaticResource Head}" Text="{{keyHead}}"/>
                <Button x:Name="KeyBoost" Margin="0,0,0,8"/>
                <Button x:Name="KeyRestore" Margin="0,0,0,8"/>
                <Button x:Name="KeyOverlay"/>
                <TextBlock Foreground="#8E92B2" FontSize="12" TextWrapping="Wrap" Margin="0,12,0,0" Text="{{keyHint}}"/>
              </StackPanel>
            </Grid>
          </DockPanel>
        </Border>

        <Border x:Name="LogCard" Grid.ColumnSpan="2" Style="{StaticResource Card}" Margin="0,0,12,0" Visibility="Collapsed">
          <DockPanel>
            <DockPanel DockPanel.Dock="Top" Margin="0,0,0,10">
              <Button x:Name="LogBack" DockPanel.Dock="Left" Content="{{bBack}}" Background="#C4245A" FontWeight="Bold"/>
              <Button x:Name="LogCopy" DockPanel.Dock="Right" Content="{{bCopy}}"/>
              <TextBlock x:Name="LogTitle" FontSize="16" FontWeight="Bold" Foreground="#FF7A9E" VerticalAlignment="Center" HorizontalAlignment="Center"/>
            </DockPanel>
            <TextBox x:Name="LogBox" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
                     Background="Transparent" BorderThickness="0" Foreground="#D3D6F0" FontFamily="Consolas" FontSize="12"/>
          </DockPanel>
        </Border>
      </Grid>

      <DockPanel Grid.Row="2" Margin="0,10,0,0">
        <TextBlock x:Name="ResultTitle" DockPanel.Dock="Top" Margin="2,0,0,6" FontSize="12" Foreground="#FF7A9E"/>
        <UniformGrid x:Name="Results" Columns="5" Margin="-4,0"/>
      </DockPanel>

      <UniformGrid Grid.Row="3" Columns="10" Margin="-3,0" VerticalAlignment="Bottom">
        <Button x:Name="Overlay" Content="{{bFps}}" Tag="&#xE9D9;" Style="{StaticResource Foot}"/>
        <Button x:Name="Details" Content="{{bLog}}" Tag="&#xE7C3;" Style="{StaticResource Foot}"/>
        <Button x:Name="Preview" Content="{{bPreview}}" Tag="&#xE890;" Style="{StaticResource Foot}"/>
        <Button x:Name="Report" Content="{{bReport}}" Tag="&#xE9D2;" Style="{StaticResource Foot}"/>
        <Button x:Name="Heavy" Content="{{bHeavy}}" Tag="&#xE73A;" Style="{StaticResource Foot}"/>
        <Button x:Name="Check" Content="{{bCheck}}" Tag="&#xE768;" Style="{StaticResource Foot}"/>
        <Button x:Name="Analyze" Content="{{bAnalyze}}" Tag="&#xE721;" Style="{StaticResource Foot}"/>
        <Button x:Name="Speed" Content="{{bSpeed}}" Tag="&#xEC4A;" Style="{StaticResource Foot}"/>
        <Button x:Name="Specs" Content="{{bSpecs}}" Tag="&#xE977;" Style="{StaticResource Foot}"/>
        <Button x:Name="Quit" Content="{{bQuit}}" Tag="&#xE7E8;" Style="{StaticResource Foot}"/>
      </UniformGrid>
    </Grid>
   </Grid>
  </Border>
  </Viewbox>
</Window>
"@
$xns='http://schemas.microsoft.com/winfx/2006/xaml'
$script:localized=@();$auto=0
foreach($node in $xaml.SelectNodes('//@Text | //@Content | //@ToolTip')){
    if($node.Value -match '^\{\{(\w+)\}\}$'){
        $key=$Matches[1];$element=$node.OwnerElement
        $name=$element.GetAttribute('Name',$xns)
        if(-not $name){$name="L$((++$auto))";[void]$element.SetAttribute('Name',$xns,$name)}
        $script:localized+=,@($name,$node.LocalName,$key);$node.Value=T $key
    }
}
$window=[Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
# Viewbox tasarimi her ekrana sigdirir; kaydirma cubugu yok.
$area=[Windows.SystemParameters]::WorkArea
$fit=[math]::Min(1,[math]::Min(($area.Width-20)/1204,($area.Height-20)/744))
$window.Width=1204*$fit;$window.Height=744*$fit
$iconFile=Join-Path $appRoot 'assets\buko.ico'
if(Test-Path -LiteralPath $iconFile){$window.Icon=[Windows.Media.Imaging.BitmapFrame]::Create([Uri]$iconFile)}
$ui=@{}
$xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object {
    $n=$_.GetAttribute('Name','http://schemas.microsoft.com/winfx/2006/xaml')
    if($n){$found=$window.FindName($n);if($found){$ui[$n]=$found}}
}
foreach($k in @($script:Options.Keys)){$ui[$k].IsChecked=$script:Options[$k]}
$hasNvidia=[bool](Get-Command nvidia-smi.exe -ErrorAction SilentlyContinue)
if(-not $hasNvidia){$ui.Gpu.IsChecked=$false;$ui.Gpu.IsEnabled=$false;$ui.Gpu.Content=(T 'gpuNo')}

function Brush($hex){[Windows.Media.BrushConverter]::new().ConvertFromString($hex)}

# ---- Animasyon: yalniz pencere onde ve oyun kapaliyken calisir, 30 kare/sn ----
function Anim($from,$to,$seconds,[switch]$AutoReverse) {
    $a=New-Object Windows.Media.Animation.DoubleAnimation($from,$to,[Windows.Duration][TimeSpan]::FromSeconds($seconds))
    $a.RepeatBehavior=[Windows.Media.Animation.RepeatBehavior]::Forever
    $a.AutoReverse=[bool]$AutoReverse
    [Windows.Media.Animation.Timeline]::SetDesiredFrameRate($a,60)
    return $a
}
$script:animating=''
function SetAnimation([string]$mode) {   # '', 'idle', 'busy'
    if($script:animating -eq $mode){return}
    $script:animating=$mode
    $spin=[Windows.Media.RotateTransform]::AngleProperty
    if(-not $mode){
        $ui.Ring1.RenderTransform.BeginAnimation($spin,$null);$ui.Ring2.RenderTransform.BeginAnimation($spin,$null)
        $ui.Glow.BeginAnimation([Windows.UIElement]::OpacityProperty,$null)
        return
    }
    $fast=$mode -eq 'busy'
    $ui.Ring1.RenderTransform.BeginAnimation($spin,(Anim 0 360 $(if($fast){1.4}else{14})))
    $ui.Ring2.RenderTransform.BeginAnimation($spin,(Anim 360 0 $(if($fast){2.2}else{24})))
    $ui.Glow.BeginAnimation([Windows.UIElement]::OpacityProperty,(Anim 0.25 $(if($fast){0.95}else{0.55}) $(if($fast){0.5}else{2.4}) -AutoReverse))
}
function UpdateAnimation {
    if($window.WindowState -eq 'Minimized' -or (GameRunning)){SetAnimation ''}
    elseif($script:job){SetAnimation 'busy'}
    elseif($window.IsActive -or $Snapshot){SetAnimation 'idle'}
    else{SetAnimation ''}
}

# ---- Karsilastirma kartlari ----
function AddCard($title,$value,$detail,$color,$ratio) {
    $card=New-Object Windows.Controls.Border
    $card.Style=$window.FindResource('Card');$card.Margin='4,0';$card.Padding='12,7'
    $stack=New-Object Windows.Controls.StackPanel
    foreach($row in @(@($title,11,'#8E92B2','Normal'),@($value,17,'#F2F3FF','Bold'),@($detail,12,$color,'SemiBold'))){
        $t=New-Object Windows.Controls.TextBlock
        $t.Text=$row[0];$t.FontSize=$row[1];$t.Foreground=Brush $row[2];$t.FontWeight=$row[3];$t.TextWrapping='Wrap'
        [void]$stack.Children.Add($t)
    }
    $bar=New-Object Windows.Controls.Border
    $bar.Height=4;$bar.CornerRadius=2;$bar.Background=$window.FindResource('Neon');$bar.HorizontalAlignment='Left';$bar.Margin='0,6,0,0'
    $bar.Width=0
    [void]$stack.Children.Add($bar)
    $grow=New-Object Windows.Media.Animation.DoubleAnimation(0,(110*[math]::Max(0.05,[math]::Min(1,$ratio))),[Windows.Duration][TimeSpan]::FromSeconds(0.9))
    $grow.EasingFunction=New-Object Windows.Media.Animation.CubicEase
    $bar.BeginAnimation([Windows.FrameworkElement]::WidthProperty,$grow)
    $card.Child=$stack;[void]$ui.Results.Children.Add($card)
}
function ShowResults {
    $ui.Results.Children.Clear()
    $data=$null
    if($Demo){$data=[pscustomobject]@{Time='demo';Before=[pscustomobject]@{FreeRam=14.5;Processes=260;CpuLoad=9.1;CpuScore=41000;GpuLoad=8;Vram=2.4};After=[pscustomobject]@{FreeRam=24.8;Processes=171;CpuLoad=1.4;CpuScore=42100;GpuLoad=1;Vram=0.7}}}
    elseif(Test-Path -LiteralPath $measureFile){try{$data=Get-Content -LiteralPath $measureFile -Raw | ConvertFrom-Json}catch{}}
    if(-not $data){
        $ui.ResultTitle.Text=(T 'baNone')
        foreach($t in 'cRam','cScore','cLoad','cProc','cGpu'){AddCard (T $t) '-' (T 'cWait') '#8E92B2' 0.05}
        return
    }
    $b=$data.Before;$a=$data.After
    $ui.ResultTitle.Text=(T 'baHead' $data.Time)
    $good='#2BF5C6';$flat='#8E92B2'
    $d=[math]::Round($a.FreeRam-$b.FreeRam,1)
    AddCard (T 'cRam') "$($b.FreeRam) → $($a.FreeRam) GB" $(if($d -gt 0.3){T 'cFreed' $d}else{T 'cSame'}) $(if($d -gt 0.3){$good}else{$flat}) ($d/8)
    $pct=if($b.CpuScore){[math]::Round(($a.CpuScore-$b.CpuScore)*100.0/$b.CpuScore,1)}else{0}
    # Under 3% is measurement noise and is not shown as a gain.
    AddCard (T 'cScore') "$($b.CpuScore) → $($a.CpuScore)" $(if($pct -ge 3){T 'cFaster' $pct}elseif($pct -le -3){T 'cSlower' ([math]::Abs($pct))}else{T 'cNoise'}) $(if($pct -ge 3){$good}elseif($pct -le -3){'#FF7A9E'}else{$flat}) ($pct/15)
    $d=[math]::Round($b.CpuLoad-$a.CpuLoad,1)
    AddCard (T 'cLoad') "$(Pct $b.CpuLoad) → $(Pct $a.CpuLoad)" $(if($d -gt 1){T 'cLess' $d}else{T 'cNoise'}) $(if($d -gt 1){$good}else{$flat}) ($d/10)
    $d=$b.Processes-$a.Processes
    AddCard (T 'cProc') "$($b.Processes) → $($a.Processes)" $(if($d -gt 0){T 'cClosed' $d}else{T 'cSame'}) $(if($d -gt 0){$good}else{$flat}) ($d/100)
    if($null -ne $a.Vram){
        $d=[math]::Round($b.Vram-$a.Vram,1)
        AddCard (T 'cGpu') "$(Pct $b.GpuLoad) → $(Pct $a.GpuLoad)" $(if($d -gt 0.1){T 'cVram' $d}else{T 'cSame'}) $(if($d -gt 0.1){$good}else{$flat}) ($d/2)
    }else{AddCard (T 'cGpu') '-' (T 'nvidiaOnly') $flat 0.05}
}

# ---- Is yonetimi ----
$script:job=$null
$buttons='Turbo','Restore','Preview','Report','Heavy','Check','Analyze','Specs','ScreensNow','ScreensBack'
function RefreshState {
    $pending=HasPendingRestore
    $ui.Restore.IsEnabled=$pending -and -not $script:job
    if($pending){
        $ui.BadgeText.Text="● $(T 'turboOn')";$ui.Badge.Background=Brush '#FF2D6F';$ui.BadgeText.Foreground=Brush '#FFFFFF'
        $ui.TurboText.Text=(T 'turboOn');$ui.TurboIcon.Text='🚀'
    }else{
        $ui.BadgeText.Text=(T 'normal');$ui.Badge.Background=Brush '#171927';$ui.BadgeText.Foreground=Brush '#8E92B2'
        $ui.TurboText.Text=(T 'boost');$ui.TurboIcon.Text='⚡'
    }
}
function AddLog([string]$m){if($m.StartsWith('@I')){SpecLine $m;return};if($m.StartsWith('@')){$script:scanLines.Enqueue($m);return};$ui.LogBox.AppendText("$m`r`n");$ui.LogBox.ScrollToEnd();$line=$m.Trim().Split("`n")[0];if($line){$ui.Status.Text=$line}}
function StartJob([string]$command) {
    if($script:job){return}
    foreach($k in @($script:Options.Keys)){$script:Options[$k]=[bool]$ui[$k].IsChecked}
    if(-not $SelfTest){SaveOptions}
    foreach($b in $buttons){$ui[$b].IsEnabled=$false}
    $ps=[PowerShell]::Create();$ps.Runspace=$runspace
    [void]$ps.AddScript({
        param($command,$options,$lang)
        try{
            if($lang -ne $script:Lang){SetLanguage $lang}
            foreach($k in @($options.Keys)){$script:Options[$k]=$options[$k]}
            & ([scriptblock]::Create($command))
        }catch{Say (T 'error' $_.Exception.Message)}
    }).AddArgument($command).AddArgument($script:Options.Clone()).AddArgument($script:Lang)
    $script:job=@{Shell=$ps;Handle=$ps.BeginInvoke()}
    if($command -eq 'PrepareGameSession'){$ui.TurboText.Text=(T 'working')}
    UpdateAnimation
}
function FinishJob {
    try{[void]$script:job.Shell.EndInvoke($script:job.Handle)}catch{AddLog (T 'error' $_.Exception.Message)}
    $script:job.Shell.Dispose();$script:job=$null
    foreach($b in $buttons){$ui[$b].IsEnabled=$true}
    RefreshState;ShowResults;UpdateAnimation
    if($ui.PanelMon.Visibility -eq 'Visible'){ShowMonitors}
    FinishUpdate
}

$poll=New-Object Windows.Threading.DispatcherTimer
$poll.Interval=[TimeSpan]::FromMilliseconds(150)
$poll.Add_Tick({
    $m=$null
    while($queue.TryDequeue([ref]$m)){AddLog $m}
    if($script:job -and $script:job.Handle.IsCompleted){
        while($queue.TryDequeue([ref]$m)){AddLog $m}
        FinishJob
    }
})
$poll.Start()
$watch=New-Object Windows.Threading.DispatcherTimer
$watch.Interval=[TimeSpan]::FromSeconds(8)
$watch.Add_Tick({
    try{if($ui.Priority.IsChecked -and -not $script:job){BoostGame};UpdateAnimation}catch{}
})
$watch.Start()

$ui.Turbo.Add_Click({
    if($script:job){return}
    $msg=T 'confirm'
    if($ui.Apps.IsChecked){$msg+=' '+(T 'confirmApps')+$(if($ui.AI.IsChecked){' '+(T 'confirmAI')})}
    if($ui.Gpu.IsChecked){$msg+="`n`n"+(T 'confirmGpu')}
    if([Windows.MessageBox]::Show($window,"$msg`n`n$(T 'continue')",'BUKO Turbo','YesNo','Warning') -eq 'Yes'){CloseLog;OpenScan 'QuickScan' 'boost'}
})
$ui.Restore.Add_Click({StartJob 'RestoreSession'})
$ui.Preview.Add_Click({if(-not $script:job){ShowView 'Preview' -Clear;StartJob 'CleanupPreview'}})
$ui.Report.Add_Click({if(-not $script:job){ShowView 'Report' -Clear;StartJob 'UsageReport'}})
$ui.Check.Add_Click({if(-not $script:job){ShowView 'Check' -Clear;StartJob 'FpsCheck'}})
$ui.Analyze.Add_Click({OpenScan 'DeepScan'})
$ui.Speed.Add_Click({OpenSpeed})
$ui.Specs.Add_Click({OpenSpecs})
$ui.ScreensNow.Add_Click({StartJob 'ScreensOff'})
$ui.ScreensBack.Add_Click({StartJob 'ScreensOn'})
$ui.Heavy.Add_Click({if($script:job){return};ShowView 'Heavy' -Clear;StartJob 'if(GameRunning){Say (T ''closeGame'')}else{SelectHeavyApps}'})
$ui.Header.Add_MouseLeftButtonDown({try{$window.DragMove()}catch{}})
$ui.Min.Add_Click({$window.WindowState='Minimized'})
$ui.Close.Add_Click({$window.Close()})
$ui.Os.Text="$(if($isWin11){'Windows 11'}else{'Windows 10'})  ·  v$appVersion"
$window.Add_Activated({UpdateAnimation})
$window.Add_Deactivated({UpdateAnimation})
$window.Add_StateChanged({UpdateAnimation})
# Is surerken kapanirsa yarim kalir.
# Kapatma tusu tepsiye indirir; tam cikis "Tamamen kapat" ile.
$script:exiting=$false;$script:balloon=$false
$window.Add_Closing({param($s,$e)
    if($script:exiting){return}
    $e.Cancel=$true
    if(-not $script:appSet.CloseToTray){$window.Dispatcher.BeginInvoke([Action]{QuitApp}) | Out-Null;return}
    $window.Hide();SetAnimation ''
    if(-not $script:balloon){$script:balloon=$true;$tray.ShowBalloonTip(3000,'BUKO Turbo',(T 'balloon'),'Info')}
})
. (Join-Path $PSScriptRoot 'Gosterge.ps1')
$handle=(New-Object Windows.Interop.WindowInteropHelper($window)).EnsureHandle()
function ShowMain { $window.Show();$window.WindowState='Normal';[void]$window.Activate();UpdateAnimation }

$tray=New-Object Windows.Forms.NotifyIcon
$tray.Icon=$(if(Test-Path -LiteralPath $iconFile){New-Object Drawing.Icon($iconFile,32,32)}else{[Drawing.SystemIcons]::Application})
$tray.Text='BUKO Turbo'
$menu=New-Object Windows.Forms.ContextMenuStrip
foreach($item in @(
    @((T 'trayOpen'),{ShowMain}),
    @((T 'kBoost'),{BoostNow}),
    @((T 'kRestore'),{RestoreNow}),
    @((T 'trayOverlay'),{ToggleOverlay}),
    @((T 'bQuit'),{QuitApp}))){
    $entry=$menu.Items.Add($item[0]);$entry.Add_Click($item[1])
}
$tray.ContextMenuStrip=$menu
$tray.Add_MouseClick({param($s,$e) if($e.Button -eq 'Left'){ShowMain}})
. (Join-Path $PSScriptRoot 'Updater-UI.ps1')
. (Join-Path $PSScriptRoot 'Scan-UI.ps1')
. (Join-Path $PSScriptRoot 'Settings-UI.ps1')
. (Join-Path $PSScriptRoot 'Speed-UI.ps1')
. (Join-Path $PSScriptRoot 'Specs-UI.ps1')

$script:fpsTest=$null
function BoostNow {
    if($script:job){return}
    $before=AverageFps 10
    $script:fpsTest=$(if($before){@{Before=$before;Due=$null}}else{$null})
    Toast (T 'tBoost') 8
    StartJob 'PrepareGameSession'
}
function RestoreNow {
    if($script:job -or -not (HasPendingRestore)){Toast (T 'tNothing') 3;return}
    $script:fpsTest=$null
    Toast (T 'tRestore') 6
    StartJob 'RestoreSession'
}
# Oyunda yanlislikla basmak uygulamalari kapatmasin: 4 sn icinde iki kez.
$script:armed=[datetime]::MinValue
function BoostKey {
    if(((Get-Date)-$script:armed).TotalSeconds -lt 4){$script:armed=[datetime]::MinValue;BoostNow}
    else{$script:armed=Get-Date;Toast (T 'tAgain' $script:settings.Boost) 4}
}
function CheckFpsTest {
    if(-not $script:fpsTest -or $script:job){return}
    if(-not $script:fpsTest.Due){$script:fpsTest.Due=(Get-Date).AddSeconds(14);return}
    if((Get-Date) -lt $script:fpsTest.Due){return}
    $b=$script:fpsTest.Before;$a=AverageFps 10;$script:fpsTest=$null
    if($a -and $a.Pid -eq $b.Pid){
        $pct=[math]::Round(($a.Fps-$b.Fps)*100.0/$b.Fps,1)
        $note=$(if([math]::Abs($pct) -lt 3){T 'cNoise'}else{Pct $pct})
        $text=T 'fpsTest' $b.Fps $a.Fps $note
    }else{$text=T 'fpsTestNo'}
    $ui.FpsResult.Text=$text;$ui.FpsResult.Visibility='Visible';AddLog $text;Toast $text 10
}
function QuitApp {
    if($script:job){ShowMain;AddLog (T 'busy');return}
    if(HasPendingRestore){
        ShowMain
        $r=[Windows.MessageBox]::Show($window,(T 'quitAsk'),'BUKO Turbo','YesNoCancel','Question')
        if($r -eq 'Cancel'){return}
        if($r -eq 'Yes'){$script:quitAfter=$true;StartJob 'RestoreSession';return}
    }
    $script:exiting=$true
    [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
}
$ui.Quit.Add_Click({QuitApp})
$ui.Overlay.Add_Click({ToggleOverlay})

# Kisayol dugmeleri
$keyNames=@{KeyBoost=@('Boost',(T 'kBoost'));KeyRestore=@('Restore',(T 'kRestore'));KeyOverlay=@('Overlay',(T 'kOverlay'))}
$script:capture=$null
function ShowKeys { foreach($n in $keyNames.Keys){$ui[$n].Content="$($keyNames[$n][1]): $($script:settings[$keyNames[$n][0]])"} }
function ApplyKeys {
    $failed=RegisterKeys $handle
    if($failed.Count -and -not $Snapshot){AddLog (T 'keyTaken' ($failed -join ', '))}
    ShowKeys
}
foreach($n in $keyNames.Keys){
    $ui[$n].Add_Click({param($s,$e)
        UnregisterKeys $handle
        $script:capture=$s.Name;$s.Content=(T 'pressKey')
    })
}
$window.Add_PreviewKeyDown({param($s,$e)
    if(-not $script:capture){return}
    $e.Handled=$true
    $key=$(if($e.Key -eq 'System'){$e.SystemKey}else{$e.Key})
    if("$key" -match '^(LeftCtrl|RightCtrl|LeftAlt|RightAlt|LeftShift|RightShift|LWin|RWin)$'){return}
    $which=$keyNames[$script:capture][0];$script:capture=$null
    if("$key" -ne 'Escape'){
        $mods=[Windows.Input.Keyboard]::Modifiers
        $text=''
        if($mods -band [Windows.Input.ModifierKeys]::Control){$text+='Ctrl+'}
        if($mods -band [Windows.Input.ModifierKeys]::Alt){$text+='Alt+'}
        if($mods -band [Windows.Input.ModifierKeys]::Shift){$text+='Shift+'}
        # Tek harf genel kisayol olursa yazi yazilamaz.
        if(-not $text -and "$key" -notmatch '^F\d+$'){AddLog (T 'keyNeedMod')}
        elseif(@($script:settings.Boost,$script:settings.Restore,$script:settings.Overlay) -contains "$text$key"){AddLog (T 'keyUsed')}
        else{$script:settings[$which]="$text$key";SaveSettings}
    }
    ApplyKeys
})
function HotKey([int]$id) {
    try{switch($id){1{BoostKey}2{RestoreNow}3{ToggleOverlay}}}catch{AddLog (T 'error' $_.Exception.Message)}
}
$keyPoll=New-Object Windows.Threading.DispatcherTimer
$keyPoll.Interval=[TimeSpan]::FromMilliseconds(80)
$keyPoll.Add_Tick({if($script:polled.Count){foreach($id in @(PollKeys)){HotKey $id}}})
$keyPoll.Start()
$source=[Windows.Interop.HwndSource]::FromHwnd($handle)
$source.AddHook({param($h,$msg,$wParam,$lParam,[ref]$handled)
    if($msg -eq 0x0312){
        HotKey $wParam.ToInt32()
        $handled.Value=$true
    }
    return [IntPtr]::Zero
})
# ---- Sekmeler ----
function ShowTab([string]$name) {
    foreach($t in 'Set','Mon','Ov','Keys','App'){
        $ui["Panel$t"].Visibility=$(if($t -eq $name){'Visible'}else{'Collapsed'})
        $ui["Tab$t"].Background=Brush $(if($t -eq $name){'#C4245A'}else{'#171927'})
    }
    if($name -eq 'Mon'){ShowMonitors}
    if($name -eq 'Ov'){ShowOverlayPanel}
    if($name -eq 'App'){ShowAppPanel}
}
$ui.TabSet.Add_Click({ShowTab 'Set'});$ui.TabOv.Add_Click({ShowTab 'Ov'});$ui.TabApp.Add_Click({ShowTab 'App'});$ui.TabMon.Add_Click({ShowTab 'Mon'});$ui.TabKeys.Add_Click({ShowTab 'Keys'})

# ---- Ekran secimi ----
function ShowMonitors {
    $ui.MonitorList.Children.Clear()
    if(HasPendingRestore){
        $t=New-Object Windows.Controls.TextBlock;$t.Text=(T 'monLocked');$t.TextWrapping='Wrap';$t.Foreground=Brush '#FFC23D'
        [void]$ui.MonitorList.Children.Add($t)
    }else{
        $disable=@(MonitorsToDisable);$i=0
        foreach($row in [GamePrepDisplays]::List()){
            $f=$row -split '\|';$i++
            $c=New-Object Windows.Controls.CheckBox
            $c.Tag=[uint32]$f[0]
            $c.Content="$i. $($f[6])  $($f[1])x$($f[2])$(if($f[5] -eq '1'){"  $(T 'mainScreen')"})"
            $c.IsEnabled=$f[5] -ne '1'
            $c.IsChecked=$c.IsEnabled -and ($disable -contains [uint32]$f[0])
            $c.Add_Click({
                $ids=@($ui.MonitorList.Children | Where-Object {$_.IsChecked} | ForEach-Object {$_.Tag})
                ConvertTo-Json -InputObject @{Disable=$ids} | Set-Content -LiteralPath $monitorFile -Encoding UTF8
            })
            [void]$ui.MonitorList.Children.Add($c)
        }
    }
    $ui.ScreensNow.IsEnabled=-not (Test-Path -LiteralPath $displayBackup) -and -not $script:job
    $ui.ScreensBack.IsEnabled=(Test-Path -LiteralPath $displayBackup) -and -not $script:job
}
function ShowOverlayScreen {
    $n=[int]$script:settings.Screen;$screens=[Windows.Forms.Screen]::AllScreens
    $ui.OverlayScreen.Content=$(if($n -ge 1 -and $n -le $screens.Count){"$(T 'screenN') $n  ($($screens[$n-1].Bounds.Width)x$($screens[$n-1].Bounds.Height))"}else{T 'gameScreen'})
}
# ---- Overlay tab ----
function ShowOverlayPanel {
    ShowOverlayScreen
    $on=$script:settings.ShowOverlay
    $ui.OvMaster.Content="$(T 'ovMaster'): $(T $(if($on){'oOn'}else{'oOff'}))   [$($script:settings.Overlay)]"
    $ui.OvMaster.Background=Brush $(if($on){'#C4245A'}else{'#171927'})
    foreach($c in 'TL','TR','BL','BR'){$ui["Corner$c"].Background=Brush $(if($script:settings.Corner -eq $c){'#C4245A'}else{'#171927'})}
    $ui.OvSize.Content="$(T 'ovSize'): $(@('S','M','L')[[int]$script:settings.Size])"
    $ui.OvAlphaButton.Content="$(T 'ovAlpha'): $(Pct $script:settings.Alpha)"
    $ui.ItemList.Children.Clear()
    foreach($name in $itemNames){
        $box=New-Object Windows.Controls.CheckBox
        $text=New-Object Windows.Controls.TextBlock;$text.Text=T "i$name";$text.TextWrapping='Wrap'
        $box.Content=$text;$box.Tag=$name;$box.FontSize=10.5;$box.Margin='0,1,8,1';$box.IsChecked=$script:items[$name]
        $box.Add_Click({param($s,$e) $script:items[$s.Tag]=[bool]$s.IsChecked;SaveSettings})
        [void]$ui.ItemList.Children.Add($box)
    }
}
foreach($c in 'TL','TR','BL','BR'){
    $ui["Corner$c"].Tag=$c
    $ui["Corner$c"].Add_Click({param($s,$e) $script:settings.Corner=$s.Tag;SaveSettings;ShowOverlayPanel;ApplyOverlayStyle})
}
$ui.OvMaster.Add_Click({ToggleOverlay})
$ui.OvSize.Add_Click({$script:settings.Size=([int]$script:settings.Size+1)%3;SaveSettings;ShowOverlayPanel;ApplyOverlayStyle})
$ui.OvAlphaButton.Add_Click({$script:settings.Alpha=$(if([int]$script:settings.Alpha -le 45){92}elseif([int]$script:settings.Alpha -le 65){45}elseif([int]$script:settings.Alpha -le 80){65}else{80});SaveSettings;ShowOverlayPanel;ApplyOverlayStyle})
$ui.OvOnly.Add_Click({foreach($n in $itemNames){$script:items[$n]=$false};SaveSettings;ShowOverlayPanel})
$ui.OvAll.Add_Click({foreach($n in $itemNames){$script:items[$n]=$true};SaveSettings;ShowOverlayPanel})
$ui.OverlayScreen.Add_Click({
    $script:settings.Screen=([int]$script:settings.Screen+1)%([Windows.Forms.Screen]::AllScreens.Count+1)
    SaveSettings;ShowOverlayScreen
})

# ---- Canli degerler (yalniz pencere gorunurken cizilir) ----
function ShowLive($cpu,$ram,$gpu) {
    $ui.CpuVal.Text='{0}   {1}' -f (T 'cpu'),(Pct $cpu);$ui.CpuBar.Value=$cpu
    $ui.RamVal.Text='RAM   {0:0.0} / {1:0} GB' -f $ram[0],$ram[1];$ui.RamBar.Value=$ram[0]*100/$ram[1]
    if($gpu){
        $ui.GpuVal.Text='{0}   {1}' -f (T 'gpu'),(Pct $gpu[0]);$ui.GpuBar.Value=$gpu[0]
        $parts=@()
        if($gpu[1] -ge 0){$parts+='{0:0} °C' -f $gpu[1]}
        $parts+='VRAM {0:0.0} GB' -f $gpu[2]
        if($gpu[5] -ge 0){$parts+='{0:0} W' -f $gpu[5];$parts+='{0:0} MHz' -f $gpu[3]}
        $ui.TempVal.Text=$parts -join '   '
    }else{$ui.GpuVal.Text="$(T 'gpu')"}
    if($script:lastGame){$game=$script:lastGame}else{$game=@($script:compare.Keys)[0]}
    if($Demo){$ui.FpsGame.Text='FPS: Demo';$ui.FpsOff.Text='142';$ui.FpsOn.Text='157';$ui.FpsDelta.Text=(T 'delta' 10.6);return}
    if($game){
        $c=Comparison $game
        $ui.FpsGame.Text="FPS: $game"
        $ui.FpsOff.Text=$(if($c.Off){"$($c.Off)"}else{'--'});$ui.FpsOn.Text=$(if($c.On){"$($c.On)"}else{'--'})
        $ui.FpsDelta.Text=$(if($null -eq $c.Delta){T 'both'}elseif([math]::Abs($c.Delta) -lt 3){T 'deltaNone' $c.Delta}else{T 'delta' $c.Delta})
    }else{$ui.FpsDelta.Text=(T 'fpsHint' $script:settings.Overlay)}
}

# ---- Oyun acilinca otomatik hizlandir, kapaninca geri al ----
$script:auto=$false;$script:gameGone=$null;$script:autoTick=0
function AutoMode {
    if(-not $ui.AutoGame.IsChecked -and -not $script:auto){return}
    if($script:job -or (++$script:autoTick % 5)){return}
    if(GameRunning){
        $script:gameGone=$null
        if($ui.AutoGame.IsChecked -and -not $script:auto -and -not (HasPendingRestore)){$script:auto=$true;BoostNow}
    }elseif($script:auto){
        if(-not $script:gameGone){$script:gameGone=Get-Date}
        elseif(((Get-Date)-$script:gameGone).TotalSeconds -ge 30){$script:auto=$false;RestoreNow}
    }
}
ShowTab 'Set';[void][BukoGauge]::Cpu()

$second=New-Object Windows.Threading.DispatcherTimer
$second.Interval=[TimeSpan]::FromSeconds(1)
$second.Add_Tick({try{
    if($showEvent.WaitOne(0)){ShowMain}
    $cpu=[BukoGauge]::Cpu();$ram=[BukoGauge]::Ram();$gpu=GpuRead
    TickOverlay $cpu $ram $gpu;CheckFpsTest;AutoMode
    if($window.IsVisible -and $window.WindowState -ne 'Minimized'){ShowLive $cpu $ram $gpu}
    if($script:quitAfter -and -not $script:job){$script:quitAfter=$false;if(-not (HasPendingRestore)){QuitApp}}
}catch{}
    if(-not $Snapshot -and -not $SelfTest){try{TickUpdate}catch{}}
})

RefreshState;ShowResults
if(HasPendingRestore){AddLog (T 'pending')}else{AddLog (T 'ready')}
# ---- Language: flags; everything is re-read and redrawn in place ----
$flagArt=@{
    tr='<Rectangle Canvas.Left="0" Canvas.Top="0" Width="24" Height="16" Fill="#E30A17"/><Ellipse Canvas.Left="4" Canvas.Top="4" Width="8" Height="8" Fill="White"/><Ellipse Canvas.Left="6" Canvas.Top="4.8" Width="6.4" Height="6.4" Fill="#E30A17"/><Polygon Points="13,8 17.4,6.6 14.7,10.3 14.7,5.7 17.4,9.4" Fill="White" FillRule="Nonzero"/>'
    en='<Rectangle Canvas.Left="0" Canvas.Top="0" Width="24" Height="16" Fill="#012169"/><Path Data="M0,0 L24,16 M24,0 L0,16" Stroke="White" StrokeThickness="3.4"/><Path Data="M0,0 L24,16 M24,0 L0,16" Stroke="#C8102E" StrokeThickness="1.3"/><Rectangle Canvas.Left="9" Width="6" Height="16" Fill="White"/><Rectangle Canvas.Top="5" Width="24" Height="6" Fill="White"/><Rectangle Canvas.Left="10.3" Width="3.4" Height="16" Fill="#C8102E"/><Rectangle Canvas.Top="6.3" Width="24" Height="3.4" Fill="#C8102E"/>'
    de='<Rectangle Canvas.Left="0" Canvas.Top="0" Width="24" Height="5.4" Fill="#111111"/><Rectangle Canvas.Left="0" Canvas.Top="5.3" Width="24" Height="5.4" Fill="#DD0000"/><Rectangle Canvas.Left="0" Canvas.Top="10.6" Width="24" Height="5.4" Fill="#FFCE00"/>'
    es='<Rectangle Canvas.Left="0" Canvas.Top="0" Width="24" Height="16" Fill="#AA151B"/><Rectangle Canvas.Left="0" Canvas.Top="4" Width="24" Height="8" Fill="#F1BF00"/>'
    fr='<Rectangle Canvas.Left="0" Canvas.Top="0" Width="8" Height="16" Fill="#0055A4"/><Rectangle Canvas.Left="8" Canvas.Top="0" Width="8" Height="16" Fill="#FFFFFF"/><Rectangle Canvas.Left="16" Canvas.Top="0" Width="8" Height="16" Fill="#EF4135"/>'
    ru='<Rectangle Canvas.Left="0" Canvas.Top="0" Width="24" Height="5.4" Fill="#FFFFFF"/><Rectangle Canvas.Left="0" Canvas.Top="5.3" Width="24" Height="5.4" Fill="#0039A6"/><Rectangle Canvas.Left="0" Canvas.Top="10.6" Width="24" Height="5.4" Fill="#D52B1E"/>'
}
function MarkLanguage { foreach($b in @($ui.Langs.Children)+@($ui.Langs2.Children)){$b.Background=Brush $(if($b.Tag -eq $script:Lang){'#C4245A'}else{'#171927'})} }
function ApplyLanguage([string]$code) {
    if($script:job -or $code -eq $script:Lang){return}
    SetLanguage $code
    Set-Content -LiteralPath $langFile -Value $code -Encoding ASCII
    foreach($l in $script:localized){$window.FindName($l[0]).($l[1])=T $l[2]}
    if(-not $hasNvidia){$ui.Gpu.Content=(T 'gpuNo')}
    $keyNames.KeyBoost[1]=T 'kBoost';$keyNames.KeyRestore[1]=T 'kRestore';$keyNames.KeyOverlay[1]=T 'kOverlay'
    $menuKeys='trayOpen','kBoost','kRestore','trayOverlay'
    for($n=0;$n -lt $menuKeys.Count;$n++){$menu.Items[$n].Text=T $menuKeys[$n]}
    $menu.Items[$menu.Items.Count-1].Text=T 'bQuit'
    RefreshTrayTexts;ShowUpdateButton
    if($script:view){$ui.LogTitle.Text=T $viewTitles[$script:view]}
    ShowAppPanel
    ShowSpeedTexts;ShowSpecTexts
    RefreshState;ShowResults;ShowKeys;ShowMonitors;ShowOverlayPanel;MarkLanguage
    $ui.Status.Text=T $(if(HasPendingRestore){'pending'}else{'ready'})
}
$languageNames=@{tr='Türkçe';en='English';de='Deutsch';es='Español';fr='Français';ru='Русский'}
foreach($code in $languages){
    $button=New-Object Windows.Controls.Button
    $button.Tag=$code;$button.Width=50;$button.Height=28;$button.Padding='0';$button.Margin='1,0';$button.FontSize=10
    $button.Content=[Windows.Markup.XamlReader]::Parse("<StackPanel xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' Orientation='Horizontal'><Canvas Width='24' Height='16' ClipToBounds='True' Margin='0,0,4,0'>$($flagArt[$code])</Canvas><TextBlock Text='$($code.ToUpper())' VerticalAlignment='Center'/></StackPanel>")
    $button.Add_Click({param($s,$e) ApplyLanguage $s.Tag})
    [void]$ui.Langs.Children.Add($button)
    $copy=New-Object Windows.Controls.Button
    $copy.Tag=$code;$copy.Height=28;$copy.Padding='0';$copy.Margin='2';$copy.FontSize=11
    $copy.Content=[Windows.Markup.XamlReader]::Parse("<StackPanel xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' Orientation='Horizontal'><Canvas Width='24' Height='16' ClipToBounds='True' Margin='0,0,6,0'>$($flagArt[$code])</Canvas><TextBlock Text='$($languageNames[$code])' VerticalAlignment='Center'/></StackPanel>")
    $copy.Add_Click({param($s,$e) ApplyLanguage $s.Tag})
    [void]$ui.Langs2.Children.Add($copy)
}
MarkLanguage

ApplyKeys
if(-not $Snapshot -and -not $SelfTest){
    $tray.Visible=$true
    ReportUpdate
    Set-Content -LiteralPath (Join-Path $stateDir 'app.pid') -Value $PID
    if($script:settings.ShowOverlay -or $script:Options.InGame){StartSensor}
}
$ui.InGame.Add_Click({if($ui.InGame.IsChecked){$script:Options.InGame=$true;SaveOptions;StartSensor}else{$script:Options.InGame=$false;SaveOptions;if(-not $script:settings.ShowOverlay){StopSensor}}})
ApplyOverlayStyle
$second.Start()
if(-not $Snapshot -and -not $SelfTest -and -not $Hidden -and -not (Test-Path -LiteralPath $profileFile)){
    $script:scanApplyNow=-not (Test-Path -LiteralPath $optionFile);OpenScan 'DeepScan'
}
MarkFooter
if($SelfTest){
    # Yalniz geri alinabilir, uygulama kapatmayan adimlar: hazirla, sonra geri al.
    foreach($k in 'Apps','AI','Wsl','Services','Gpu','Ram'){$ui[$k].IsChecked=$false}
    $script:testStep=0
    $test=New-Object Windows.Threading.DispatcherTimer
    $test.Interval=[TimeSpan]::FromSeconds(1)
    $test.Add_Tick({
        if($script:job){$script:frames++;return}
        if($script:boostAt -or ($script:scanThen -eq 'boost' -and $scanView.Visibility -eq 'Visible')){return}
        $script:testStep++
        switch($script:testStep){
            1{OpenScan 'QuickScan' 'boost'}
            2{Write-Host "HAZIRLIK SONRASI: bekleyen=$(HasPendingRestore) ekran=$([GamePrepDisplays]::ActiveCount()) olcum=$(Test-Path $measureFile)";StartJob 'RestoreSession'}
            3{Write-Host "GERI ALMA SONRASI: bekleyen=$(HasPendingRestore) ekran=$([GamePrepDisplays]::ActiveCount())";StartJob 'FpsCheck'}
            4{OpenScan 'DeepScan'}
            {$_ -ge 5 -and $sv.ScanApply.Visibility -ne 'Visible' -and $_ -lt 40}{continue}
            {$_ -ge 5 -and $scanView.Visibility -eq 'Visible'}{Write-Host "ANALIZ: satir=$($sv.ScanList.Children.Count) puan=$($sv.ScanBig.Text) uygula=$($sv.ScanApply.Visibility)";CloseScan;ShowView 'Report' -Clear;Write-Host "GORUNUM: $($ui.LogCard.Visibility) $($ui.LogTitle.Text)";CloseLog;Write-Host "GERI DONUS: $($ui.LogCard.Visibility) analiz=$($scanView.Visibility)"}
            {$_ -ge 6 -and -not $script:netTested -and $scanView.Visibility -ne 'Visible'}{
                if($speedView.Visibility -ne 'Visible'){OpenSpeed;$sp.SpStart.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent)))}
                elseif(-not $script:speed){Write-Host "HIZ: indirme=$($spCard.down.Value.Text) yukleme=$($spCard.up.Value.Text) ping=$($spCard.ping.Value.Text) not=$($script:spResult.Grade) gecmis=$(@(SpeedHistory).Count) grafik=$($sp.SpLineDown.Points.Count)/$($sp.SpLineUp.Points.Count)";CloseSpeed;OpenSpecs;$script:netTested=$true}
                continue
            }
            {$_ -ge 6 -and $specView.Visibility -eq 'Visible'}{Write-Host "SISTEM: satir=$($script:specRows.Count) kart=$($si.SiCol0.Children.Count + $si.SiCol1.Children.Count + $si.SiCol2.Children.Count)";$specView.Visibility='Collapsed';continue}
            default{Write-Host "ARAYUZ CANLI KALDI (tik=$script:frames)";Write-Host "KISAYOL HATASI: $((RegisterKeys $handle) -join ',')"
                $window.Close();Write-Host "TEPSIYE: gorunur=$($window.IsVisible)";ShowMain;Write-Host "GERI: gorunur=$($window.IsVisible)"
                $script:settings.ShowOverlay=$true;TickOverlay 5 ([BukoGauge]::Ram()) ([BukoGauge]::Gpu());Write-Host "GOSTERGE: $($overlay.IsVisible) | $($ov.OvText.Text -replace "`n",' | ')"
                $before=$script:Lang;ShowTab 'Ov'
                foreach($code in 'en','ru',$before){ApplyLanguage $code;Write-Host "DIL $($script:Lang): $($ui.TabOv.Content) | $($ui.Restore.Content) | $($ui.Status.Text) | $($menu.Items[0].Text) | $($ui.ItemList.Children[0].Content.Text) | pencere=$($window.IsVisible)"}
                $script:update=[pscustomobject]@{Version='9.9.9'};ShowUpdateButton;Write-Host "GUNCELLEME: $($ui.Update.Content) | $(($menu.Items | ForEach-Object {$_.Text}) -join ', ')"
                Write-Host $ui.LogBox.Text;$test.Stop();QuitApp}
        }
    })
    $script:frames=0;$test.Start()
}
if($Snapshot){
    $shot=New-Object Windows.Threading.DispatcherTimer
    $shot.Interval=[TimeSpan]::FromSeconds($(if($Tab -eq 'Scan'){5}else{2}))
    $shot.Add_Tick({
        if($Tab -and -not $script:tabbed){$script:tabbed=$true
            if($Tab -eq 'Log'){ShowView 'Report';AddLog (T 'working');return}
            # sample data for the two full screens
            if($Tab -eq 'SpeedIdle'){OpenSpeed;return}
            if($Tab -eq 'Speed'){
                OpenSpeed
                $sample=@(@(412,38,12,'A'),@(398,37,13,'A'),@(240,36,19,'B'),@(431,39,12,'A'),@(377,35,14,'A')) | ForEach-Object -Begin {$n=0} -Process {$n++;[pscustomobject]@{Date="2026-12-0$(8-$n) 21:30";Down=$_[0];Up=$_[1];Ping=$_[2];Jitter=1.4;Loss=0;LoadDown=$_[2]+9;LoadUp=$_[2]+6;Server='Cloudflare';Grade=$_[3]}}
                ShowSpeedHistory $sample;ShowSpeedResult $sample[0];$sp.SpServer.Text='Cloudflare'
                DialMode $true;$script:spTarget=412.0;$script:spShown=412.0;$sp.SpUnit.Text="$(T 'spDown')  Mbps";PaintGauge 412;LightCard 'down'
                foreach($i in 0..99){$script:spDownPoints.Add([math]::Min(1,$i/22)*405+9*[math]::Sin($i/3));$script:spUpPoints.Add([math]::Min(1,$i/15)*38+[math]::Sin($i/4))}
                $window.UpdateLayout();DrawGraph;return
            }
            if($Tab -eq 'Specs'){
                OpenSpecs -NoRead
                foreach($row in "Windows|$(T 'siEdition')|Windows 11 Pro","Windows|$(T 'siVersion')|24H2 (build 26100)","$(T 'iCpu')|$(T 'siModel')|8-core desktop CPU","$(T 'iCpu')|$(T 'siCores')|8 / 16","$(T 'iCpu')|L3|32 MB","$(T 'gpu')|$(T 'siModel')|GeForce / Radeon","$(T 'gpu')|VRAM|12 GB","RAM|$(T 'siTotal')|32 GB · 2/4","RAM|$(T 'siType')|DDR5","RAM|#1|16 GB · 6000 MHz","RAM|#2|16 GB · 6000 MHz","$(T 'siBoard')|$(T 'siModel')|ATX mainboard","$(T 'siBoard')|BIOS|1.20","$(T 'siScreens')|$(T 'screenN') 1|2560x1440 · 165 Hz","$(T 'siDisks')|NVMe SSD|SSD · 1000 GB · Healthy","$(T 'siDisks')|C:|412 GB $(T 'scFree') / 930 GB","$(T 'scNet')|Ethernet|2.5 Gbps"){SpecLine "@I|$row"}
                SpecLine '@IEND';return
            }
            if($Tab -ne 'Scan'){ShowTab $Tab;return}
            # sample findings so the analysis screen can be shown without reading this PC
            OpenScan ''
            foreach($line in "ok|Windows|Windows 11 Pro (26100)|","ok|$(T 'iCpu')|8-core desktop CPU|","warn|RAM|16 GB · 2133 MHz|$(T 'xmp' 3200)","ok|$(T 'gpu')|GeForce / Radeon|","warn|$(T 'screenN') 1|2560x1440 · 60 Hz (max 165)|$(T 'advHz')","ok|Disk C:|SSD · 214 GB $(T 'scFree')|","warn|HAGS|$(T 'oOff')|$(T 'advHags')","ok|Game Mode|$(T 'oOn')|","ok|$(T 'scStartup')|7|","ok|$(T 'scTemp')|340 MB|","ok|$(T 'scNet')|Ethernet · 1 Gbps|","info|$(T 'scLaunch')|Steam, Epic|"){$script:scanLines.Enqueue("@S|$line")}
            $script:scanLines.Enqueue('@DONE|82');return}
        $shot.Stop()
        $root=$window.Content;$w=[int]$window.ActualWidth;$h=[int]$window.ActualHeight
        $bmp=New-Object Windows.Media.Imaging.RenderTargetBitmap($w,$h,96,96,[Windows.Media.PixelFormats]::Pbgra32)
        $bmp.Render($root)
        $enc=New-Object Windows.Media.Imaging.PngBitmapEncoder;$enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
        $fs=[IO.File]::Create($Snapshot);$enc.Save($fs);$fs.Close();QuitApp
    })
    $shot.Start()
}
if(-not $Hidden){$window.Show();[void]$window.Activate()}
[Windows.Threading.Dispatcher]::Run()
UnregisterKeys $handle;SaveCompare;StopSensor;$overlay.Close();$tray.Visible=$false;$tray.Dispose()
$runspace.Close()
}catch{
    if($Snapshot -or $SelfTest){throw}
    [void][Windows.MessageBox]::Show("BUKO Turbo:`n$($_.Exception.Message)",'BUKO Turbo','OK','Error')
}
